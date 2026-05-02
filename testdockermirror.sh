#!/bin/bash

# Iranian Docker Mirror Tester for Ubuntu 24.04
# Tests available Iranian mirrors and identifies working ones

set -e

# Color codes for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Test image (smallest possible)
TEST_IMAGE="alpine:latest"

# Complete list of Iranian and region-accessible Docker mirrors
MIRRORS=(
    "http://docker.devneeds.ir/"
    "https://docker.iranserver.com"
    "https://docker.haiocloud.com"
    "https://docker.arvancloud.ir"
    "https://registry.docker.ir"
    "https://docker.mobinhost.com"
    "https://hub.mecan.ir"
    "https://docker.nrp.co"
    "https://docker.kernel.ir"
    "https://focker.ir"
    "https://docker.pouyanit.com"
)

print_message() {
    echo -e "${2}${1}${NC}"
}

test_single_mirror() {
    local mirror=$1
    local temp_daemon="/tmp/daemon_test.json"
    
    # Remove trailing slash if exists for consistency
    mirror="${mirror%/}"
    
    print_message "Testing: $mirror" "$YELLOW"
    
    # Create temporary daemon config
    cat > "$temp_daemon" << EOF
{
    "registry-mirrors": ["$mirror"]
}
EOF
    
    # Backup current config
    if [ -f /etc/docker/daemon.json ]; then
        sudo cp /etc/docker/daemon.json /tmp/daemon_backup.json 2>/dev/null || true
    fi
    
    # Apply test config
    sudo cp "$temp_daemon" /etc/docker/daemon.json 2>/dev/null || true
    
    # Restart Docker
    sudo systemctl daemon-reload > /dev/null 2>&1 || true
    sudo systemctl restart docker > /dev/null 2>&1 || true
    
    # Wait for Docker to be ready
    sleep 2
    
    # Test pull with timeout
    if timeout 30 sudo docker pull "$TEST_IMAGE" > /dev/null 2>&1; then
        print_message "✓ WORKING: $mirror" "$GREEN"
        # Clean up
        sudo docker rmi "$TEST_IMAGE" > /dev/null 2>&1 || true
        return 0
    else
        print_message "✗ FAILED: $mirror" "$RED"
        return 1
    fi
}

test_mirror_connectivity() {
    local mirror=$1
    
    # Remove trailing slash
    mirror="${mirror%/}"
    
    # Test if the mirror is reachable (basic connectivity)
    if curl -s --connect-timeout 5 --max-time 10 -o /dev/null -w "%{http_code}" "$mirror/v2/" | grep -q "200\|401\|403"; then
        return 0
    else
        return 1
    fi
}

quick_test() {
    local mirror=$1
    
    print_message "Quick testing: $mirror" "$YELLOW"
    
    # Try direct pull with mirror
    if timeout 20 sudo docker pull "$TEST_IMAGE" --registry-mirror="$mirror" > /dev/null 2>&1; then
        print_message "✓ WORKING: $mirror" "$GREEN"
        sudo docker rmi "$TEST_IMAGE" > /dev/null 2>&1 || true
        return 0
    else
        print_message "✗ FAILED: $mirror" "$RED"
        return 1
    fi
}

print_header() {
    clear
    print_message "=========================================" "$BLUE"
    print_message "   Iranian Docker Mirror Tester v2.0     " "$GREEN"
    print_message "=========================================" "$BLUE"
    echo ""
    print_message "Testing mirrors accessible from Iran..." "$YELLOW"
    echo ""
}

show_results() {
    local working_mirrors=("$@")
    
    echo ""
    print_message "=========================================" "$BLUE"
    
    if [ ${#working_mirrors[@]} -eq 0 ]; then
        print_message "❌ No working mirrors found!" "$RED"
        print_message "Try using a VPN or check your internet connection." "$YELLOW"
        echo ""
        print_message "Possible reasons:" "$YELLOW"
        echo "  - Internet connection issues"
        echo "  - Mirrors are temporarily down"
        echo "  - Docker Hub is blocked in your region"
        exit 1
    fi
    
    print_message "✅ Working Mirrors Found: ${#working_mirrors[@]}" "$GREEN"
    echo ""
    
    for i in "${!working_mirrors[@]}"; do
        echo "$((i+1)). ${working_mirrors[$i]}"
    done
    
    echo ""
    print_message "=========================================" "$BLUE"
    print_message "📍 WORKING MIRROR LINKS:" "$GREEN"
    echo ""
    
    for mirror in "${working_mirrors[@]}"; do
        echo "   $mirror"
    done
    
    echo ""
    print_message "=========================================" "$BLUE"
    print_message "📝 To configure Docker with the first working mirror:" "$YELLOW"
    echo ""
    echo "   sudo tee /etc/docker/daemon.json <<EOF"
    echo "   {"
    echo "     \"registry-mirrors\": [\"${working_mirrors[0]}\"]"
    echo "   }"
    echo "   EOF"
    echo ""
    echo "   sudo systemctl restart docker"
    echo ""
    
    # Save working mirrors to file
    cat > /tmp/working_iran_mirrors.txt << EOF
# Working Iranian Docker Mirrors - Generated on $(date)
# Tested and confirmed working

${working_mirrors[@]}
EOF
    
    print_message "✅ Working mirrors saved to: /tmp/working_iran_mirrors.txt" "$GREEN"
}

configure_all_working_mirrors() {
    local working_mirrors=("$@")
    
    if [ ${#working_mirrors[@]} -eq 0 ]; then
        return
    fi
    
    print_message "Do you want to configure Docker with ALL working mirrors? (y/n)" "$YELLOW"
    read -r response
    
    if [[ "$response" =~ ^[Yy]$ ]]; then
        # Create JSON array of mirrors
        local mirrors_json="["
        for i in "${!working_mirrors[@]}"; do
            mirrors_json="$mirrors_json \"${working_mirrors[$i]}\""
            if [ $i -lt $((${#working_mirrors[@]} - 1)) ]; then
                mirrors_json="$mirrors_json,"
            fi
        done
        mirrors_json="$mirrors_json ]"
        
        sudo tee /etc/docker/daemon.json <<EOF
{
    "registry-mirrors": $mirrors_json,
    "log-driver": "json-file",
    "log-opts": {
        "max-size": "10m",
        "max-file": "3"
    }
}
EOF
        
        sudo systemctl restart docker
        print_message "✅ Docker configured with all working mirrors!" "$GREEN"
        echo ""
        print_message "Docker will try mirrors in order until one works." "$YELLOW"
    fi
}

main() {
    print_header
    
    # Check Docker installation
    if ! command -v docker &> /dev/null; then
        print_message "Docker is not installed. Please install Docker first." "$RED"
        print_message "Run: sudo apt update && sudo apt install docker.io -y" "$YELLOW"
        exit 1
    fi
    
    # Check sudo
    if [ "$EUID" -ne 0 ]; then 
        print_message "Please run with sudo: sudo ./test_iran_docker_mirrors.sh" "$RED"
        exit 1
    fi
    
    # Check if Docker service is running
    if ! sudo systemctl is-active --quiet docker; then
        print_message "Starting Docker service..." "$YELLOW"
        sudo systemctl start docker
        sleep 2
    fi
    
    local working_mirrors=()
    local counter=1
    local total=${#MIRRORS[@]}
    
    echo ""
    print_message "Testing ${total} mirrors (this may take a few minutes)..." "$BLUE"
    echo ""
    
    for mirror in "${MIRRORS[@]}"; do
        echo -n "[$counter/$total] "
        if test_single_mirror "$mirror"; then
            working_mirrors+=("$mirror")
        fi
        counter=$((counter + 1))
        echo ""
        sleep 1
    done
    
    show_results "${working_mirrors[@]}"
    
    # Ask if user wants to configure all working mirrors
    if [ ${#working_mirrors[@]} -gt 1 ]; then
        configure_all_working_mirrors "${working_mirrors[@]}"
    elif [ ${#working_mirrors[@]} -eq 1 ]; then
        print_message "Do you want to configure Docker with this mirror? (y/n)" "$YELLOW"
        read -r response
        if [[ "$response" =~ ^[Yy]$ ]]; then
            sudo tee /etc/docker/daemon.json <<EOF
{
    "registry-mirrors": ["${working_mirrors[0]}"]
}
EOF
            sudo systemctl restart docker
            print_message "✅ Docker configured successfully!" "$GREEN"
        fi
    fi
    
    echo ""
    print_message "Test completed!" "$GREEN"
}

# Run main function
main
