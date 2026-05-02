#!/bin/bash

# *****************************************************************************
# Script     : check_iran_mirrors.sh
# Purpose    : Check the status of Iranian Ubuntu mirrors for Ubuntu Noble (24.04)
# Author     : Based on community-sourced mirror lists
# Usage      : ./check_iran_mirrors.sh
# *****************************************************************************

# Color definitions for a nicer output
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[0;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# --- List of Iranian Mirrors for Ubuntu (Noble) ---
# Source: Community-maintained lists (Mirava, etc.)
declare -A MIRRORS
declare -A MIRROR_URLS
MIRRORS=(
    ["ArvanCloud (ArvanCloud)"]="http://mirror.arvancloud.ir/ubuntu/"
    ["IUT (Isfahan University of Tech)"]="http://repo.iut.ac.ir/ubuntu/"
    ["MobinHost"]="http://ubuntu.mobinhost.com/ubuntu/"
    ["Pishgaman"]="http://ubuntu.pishgaman.net/ubuntu/"
    ["Shatel"]="http://ubuntu.shatel.ir/ubuntu/"
    ["Sindad"]="http://ir.ubuntu.sindad.cloud/ubuntu/"
    ["IranServer"]="http://mirror.iranserver.com/ubuntu/"
    ["Pardisco"]="http://mirrors.pardisco.co/ubuntu/"
    ["HostIran"]="http://ubuntu.hostiran.ir/ubuntu/"
    ["ParsVDS"]="http://ubuntu.parsvds.com/ubuntu/"
    ["Faraso"]="http://mirror.faraso.org/ubuntu/"
    ["AminIDC"]="http://mirror.aminidc.com/ubuntu/"
    ["KimiaHost"]="http://ubuntu-mirror.kimiahost.com/ubuntu/"
    ["DigitalVPS"]="http://digitalvps.ir/ubuntu/"
    ["0-1.cloud"]="http://0-1.cloud/ubuntu/"
    ["Afranet"]="http://mirror.afranet.com/ubuntu/"
    ["LinuxMirrors"]="http://linuxmirrors.ir/ubuntu/"
)

# --- Function to check a single mirror ---
# It uses curl to fetch the Release file quietly and checks the HTTP status code.
check_mirror() {
    local name="$1"
    local base_url="$2"
    
    # Construct the URL for the Release file specific to Noble
    local release_url="${base_url}dists/noble/Release"
    
    # Use curl to get only the HTTP status code, follow redirects, timeout after 10 seconds
    local http_status=$(curl -o /dev/null --silent --head --write-out '%{http_code}' --max-time 10 --location "$release_url")
    
    if [[ "$http_status" -eq 200 ]]; then
        echo -e "${GREEN}[WORKING]${NC} $name"
        return 0
    else
        echo -e "${RED}[FAILED]${NC} $name - HTTP $http_status (or timeout)"
        return 1
    fi
}

# --- Function to display working mirrors with numbers and URLs ---
display_working_mirrors() {
    local working_list=("$@")
    local count=${#working_list[@]}
    
    echo ""
    echo "============================================="
    echo -e "${BLUE}✓ WORKING MIRRORS SUMMARY${NC}"
    echo "============================================="
    
    if [[ $count -eq 0 ]]; then
        echo -e "${RED}No working mirrors found.${NC}"
        return
    fi
    
    # Display each working mirror with a number
    for i in "${!working_list[@]}"; do
        local num=$((i+1))
        local mirror_name=$(echo "${working_list[$i]}" | cut -d'|' -f1)
        local mirror_url=$(echo "${working_list[$i]}" | cut -d'|' -f2)
        echo -e "${GREEN}${num})${NC} ${mirror_name}"
        echo -e "   ${BLUE}URL:${NC} ${mirror_url}"
        echo ""
    done
    
    echo "============================================="
    echo -e "${GREEN}Total working mirrors: ${count}${NC}"
    echo "============================================="
}

# --- Function to generate sources.list entries ---
generate_sources_list() {
    local working_list=("$@")
    local count=${#working_list[@]}
    
    if [[ $count -eq 0 ]]; then
        return
    fi
    
    echo ""
    echo "============================================="
    echo -e "${YELLOW}📝 QUICK COPY-PASTE FOR /etc/apt/sources.list${NC}"
    echo "============================================="
    echo -e "${YELLOW}Choose a working mirror and replace your sources.list with:${NC}"
    echo ""
    
    for i in "${!working_list[@]}"; do
        local num=$((i+1))
        local mirror_url=$(echo "${working_list[$i]}" | cut -d'|' -f2)
        
        echo -e "${GREEN}# Option ${num}${NC} - Using ${mirror_url}"
        cat << EOF
deb ${mirror_url} noble main restricted universe multiverse
deb ${mirror_url} noble-updates main restricted universe multiverse
deb ${mirror_url} noble-backports main restricted universe multiverse
deb ${mirror_url} noble-security main restricted universe multiverse

EOF
    done
    echo "============================================="
}

# --- Main execution starts here ---
echo "*********************************************"
echo "  Checking Iranian Mirrors for Ubuntu Noble  "
echo "*********************************************"
echo ""

# Arrays to store results
working_mirrors=()
failed_mirrors=()

# Iterate through all mirrors and check them
for name in "${!MIRRORS[@]}"; do
    base_url="${MIRRORS[$name]}"
    
    if check_mirror "$name" "$base_url"; then
        working_mirrors+=("${name}|${base_url}")
    else
        failed_mirrors+=("${name}|${base_url}")
    fi
done

# --- Display working mirrors with numbers and URLs ---
if [[ ${#working_mirrors[@]} -gt 0 ]]; then
    display_working_mirrors "${working_mirrors[@]}"
    
    # Ask user if they want to see ready-to-use sources.list entries
    echo ""
    read -p "Do you want to see ready-to-use sources.list entries? (y/n): " -n 1 -r
    echo ""
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        generate_sources_list "${working_mirrors[@]}"
    fi
else
    echo ""
    echo -e "${RED}=============================================${NC}"
    echo -e "${RED}No working mirrors found.${NC}"
    echo -e "${RED}=============================================${NC}"
    echo -e "${YELLOW}Please check your internet connection or try again later.${NC}"
fi

# --- Show failed mirrors summary (optional) ---
if [[ ${#failed_mirrors[@]} -gt 0 ]]; then
    echo ""
    echo "============================================="
    echo -e "${RED}✗ FAILED MIRRORS SUMMARY${NC}"
    echo "============================================="
    for i in "${!failed_mirrors[@]}"; do
        local num=$((i+1))
        local mirror_name=$(echo "${failed_mirrors[$i]}" | cut -d'|' -f1)
        echo -e "${RED}${num})${NC} ${mirror_name} ${RED}- NOT WORKING${NC}"
    done
    echo "============================================="
fi

# --- Final summary ---
echo ""
echo "---------------------------------------------"
echo -e "📊 ${BLUE}FINAL SUMMARY${NC}"
echo "---------------------------------------------"
echo -e "${GREEN}Working: ${#working_mirrors[@]}${NC} mirror(s)"
echo -e "${RED}Failed:  ${#failed_mirrors[@]}${NC} mirror(s)"
echo "---------------------------------------------"
