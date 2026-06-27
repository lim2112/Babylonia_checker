#!/data/data/com.termux/files/usr/bin/bash

# Moonton Account Checker for Termux
# ===================================

# Colors for Termux
RED='\033[1;31m'
GREEN='\033[1;32m'
YELLOW='\033[1;33m'
BLUE='\033[1;34m'
PURPLE='\033[1;35m'
CYAN='\033[1;36m'
WHITE='\033[1;37m'
NC='\033[0m'

# Configuration
ACCOUNTS_FILE="accounts.txt"
RESULTS_FILE="results.txt"
LOG_FILE="checker.log"
CONFIG_FILE="config.txt"
DELAY=3
TIMEOUT=10

# Create config file if not exists
create_config() {
    if [ ! -f "$CONFIG_FILE" ]; then
        cat > "$CONFIG_FILE" << 'EOF'
# Moonton Checker Configuration
# ==============================
# DELAY: Seconds between checks (default: 3)
# TIMEOUT: Connection timeout in seconds (default: 10)
# API_URL: Moonton API endpoint (CUSTOMIZE THIS!)

API_URL="https://api.moonton.com/v1/account/check"  # CHANGE THIS!
DELAY=3
TIMEOUT=10
EOF
        echo -e "${GREEN}[✓] Config file created: $CONFIG_FILE${NC}"
    fi
}

# Load configuration
load_config() {
    if [ -f "$CONFIG_FILE" ]; then
        source "$CONFIG_FILE"
        echo -e "${GREEN}[✓] Configuration loaded${NC}"
    fi
}

# Display banner
show_banner() {
    clear
    echo -e "${BLUE}╔══════════════════════════════════════════╗${NC}"
    echo -e "${BLUE}║               BABYLONIA v1.0             ║${NC}"
    echo -e "${BLUE}║                                          ║${NC}"
    echo -e "${BLUE}╚══════════════════════════════════════════╝${NC}"
    echo ""
}

# Check if running in Termux
check_termux() {
    if [ ! -d "/data/data/com.termux" ]; then
        echo -e "${YELLOW}[!] Not running in Termux environment${NC}"
        echo -e "${YELLOW}[!] Some features may not work${NC}"
    fi
}

# Install dependencies if missing
install_dependencies() {
    echo -e "${YELLOW}[*] Checking dependencies...${NC}"
    
    local missing=()
    
    if ! command -v curl &> /dev/null; then
        missing+=("curl")
    fi
    
    if ! command -v jq &> /dev/null; then
        missing+=("jq")
    fi
    
    if [ ${#missing[@]} -ne 0 ]; then
        echo -e "${YELLOW}[!] Installing missing packages: ${missing[*]}${NC}"
        pkg install -y "${missing[@]}"
    fi
    
    echo -e "${GREEN}[✓] All dependencies installed${NC}"
}

# Create sample accounts file
create_sample_accounts() {
    if [ ! -f "$ACCOUNTS_FILE" ]; then
        echo -e "${YELLOW}[*] Creating sample accounts file...${NC}"
        cat > "$ACCOUNTS_FILE" << 'EOF'
# Moonton Accounts
# Format: email:password
# ================================
# Add your accounts below (one per line)
# Example:
# user1@example.com:password123
# user2@example.com:password456

# Remove the # below and add your accounts
# your_email@example.com:your_password
EOF
        echo -e "${GREEN}[✓] Sample accounts file created: $ACCOUNTS_FILE${NC}"
        echo -e "${YELLOW}[!] Edit this file to add your accounts${NC}"
    fi
}

# Check single account
check_account() {
    local email="$1"
    local password="$2"
    local count="$3"
    local total="$4"
    
    # Progress bar
    local percent=$((count * 100 / total))
    echo -ne "\r${CYAN}[${count}/${total}]${NC} "
    
    echo -e "${YELLOW}Checking:${NC} $email"
    
    # API call (MODIFY THIS BASED ON ACTUAL MOONTON API)
    local response=$(curl -s -X POST "$API_URL" \
        -H "Content-Type: application/json" \
        -H "User-Agent: Mozilla/5.0 (Linux; Android) AppleWebKit/537.36" \
        -d "{\"email\":\"$email\",\"password\":\"$password\"}" \
        --connect-timeout "$TIMEOUT" \
        --max-time "$((TIMEOUT + 5))" 2>/dev/null)
    
    local exit_code=$?
    
    if [ $exit_code -ne 0 ]; then
        echo -e "${RED}[✗] Connection failed for:${NC} $email"
        echo "$email:$password - CONNECTION_FAILED - $(date '+%Y-%m-%d %H:%M:%S')" >> "$LOG_FILE"
        return 1
    fi
    
    # Check if response is empty
    if [ -z "$response" ]; then
        echo -e "${RED}[✗] Empty response for:${NC} $email"
        echo "$email:$password - EMPTY_RESPONSE - $(date '+%Y-%m-%d %H:%M:%S')" >> "$LOG_FILE"
        return 1
    fi
    
    # Parse response (MODIFY BASED ON ACTUAL API RESPONSE)
    local status=$(echo "$response" | jq -r '.status // .code // .result // "unknown"' 2>/dev/null)
    local message=$(echo "$response" | jq -r '.message // .msg // ""' 2>/dev/null)
    
    # If jq fails, fallback to grep
    if [ -z "$status" ] || [ "$status" = "null" ]; then
        if echo "$response" | grep -qi "active\|success\|ok"; then
            status="active"
        elif echo "$response" | grep -qi "banned\|blocked\|suspended"; then
            status="banned"
        elif echo "$response" | grep -qi "invalid\|not found\|inactive"; then
            status="inactive"
        else
            status="unknown"
        fi
    fi
    
    # Process result
    case "$(echo "$status" | tr '[:upper:]' '[:lower:]')" in
        "active"|"success"|"ok"|"valid")
            echo -e "${GREEN}[✓] ACTIVE:${NC} $email"
            echo "$email:$password - ACTIVE - $message - $(date '+%Y-%m-%d %H:%M:%S')" >> "$RESULTS_FILE"
            return 0
            ;;
        "banned"|"blocked"|"suspended")
            echo -e "${RED}[✗] BANNED:${NC} $email"
            echo "$email:$password - BANNED - $message - $(date '+%Y-%m-%d %H:%M:%S')" >> "$RESULTS_FILE"
            return 1
            ;;
        "inactive"|"invalid"|"not found")
            echo -e "${YELLOW}[!] INACTIVE:${NC} $email"
            echo "$email:$password - INACTIVE - $message - $(date '+%Y-%m-%d %H:%M:%S')" >> "$RESULTS_FILE"
            return 1
            ;;
        *)
            echo -e "${PURPLE}[?] UNKNOWN:${NC} $email - Status: $status"
            echo "$email:$password - UNKNOWN($status) - $message - $(date '+%Y-%m-%d %H:%M:%S')" >> "$LOG_FILE"
            return 1
            ;;
    esac
}

# Process all accounts
process_accounts() {
    # Count accounts (excluding comments and empty lines)
    local total=$(grep -v "^#" "$ACCOUNTS_FILE" | grep -v "^$" | wc -l)
    
    if [ "$total" -eq 0 ]; then
        echo -e "${RED}[!] No accounts found in $ACCOUNTS_FILE${NC}"
        echo -e "${YELLOW}[!] Please add accounts first${NC}"
        return 1
    fi
    
    echo -e "${GREEN}[*] Found $total accounts to check${NC}"
    echo -e "${YELLOW}[*] Delay between checks: ${DELAY}s${NC}"
    echo -e "${YELLOW}[*] Timeout: ${TIMEOUT}s${NC}"
    echo ""
    
    # Create results file with header
    echo "# Moonton Account Check Results" > "$RESULTS_FILE"
    echo "# Generated: $(date)" >> "$RESULTS_FILE"
    echo "# ===============================" >> "$RESULTS_FILE"
    echo "" >> "$RESULTS_FILE"
    
    local count=0
    local active=0
    local banned=0
    local inactive=0
    local failed=0
    
    # Read and process each account
    while IFS=: read -r email password || [ -n "$email" ]; do
        # Skip comments and empty lines
        [[ "$email" =~ ^#.*$ ]] && continue
        [[ -z "$email" ]] && continue
        
        # Trim whitespace
        email=$(echo "$email" | xargs)
        password=$(echo "$password" | xargs)
        
        # Validate
        if [ -z "$email" ] || [ -z "$password" ]; then
            echo -e "${RED}[!] Invalid format for: $email${NC}"
            continue
        fi
        
        count=$((count + 1))
        
        # Check account
        check_account "$email" "$password" "$count" "$total"
        local result=$?
        
        # Count results
        if [ $result -eq 0 ]; then
            active=$((active + 1))
        else
            # Check last entry in results file
            if [ -f "$RESULTS_FILE" ]; then
                local last_status=$(tail -n 1 "$RESULTS_FILE" | grep -o "ACTIVE\|BANNED\|INACTIVE")
                if [ "$last_status" = "BANNED" ]; then
                    banned=$((banned + 1))
                elif [ "$last_status" = "INACTIVE" ]; then
                    inactive=$((inactive + 1))
                else
                    failed=$((failed + 1))
                fi
            fi
        fi
        
        # Add delay
        if [ $count -lt $total ]; then
            echo -e "${CYAN}[*] Waiting ${DELAY}s before next check...${NC}"
            sleep "$DELAY"
        fi
        
        echo ""
        
    done < "$ACCOUNTS_FILE"
    
    # Show summary
    echo -e "${BLUE}╔══════════════════════════════════════════╗${NC}"
    echo -e "${BLUE}║            CHECK COMPLETE              ║${NC}"
    echo -e "${BLUE}╚══════════════════════════════════════════╝${NC}"
    echo -e "${GREEN}✓ Active:   $active${NC}"
    echo -e "${RED}✗ Banned:   $banned${NC}"
    echo -e "${YELLOW}! Inactive: $inactive${NC}"
    echo -e "${PURPLE}? Failed:   $failed${NC}"
    echo ""
    echo -e "${CYAN}[*] Results saved to: $RESULTS_FILE${NC}"
    echo -e "${CYAN}[*] Logs saved to: $LOG_FILE${NC}"
}

# Show menu
show_menu() {
    echo ""
    echo -e "${BLUE}┌─────────────────────────────────────┐${NC}"
    echo -e "${BLUE}│           MAIN MENU                 │${NC}"
    echo -e "${BLUE}├──────────────────────────────────── ┤${NC}"
    echo -e "${BLUE}│${NC} 1. ${GREEN}Start Checking Accounts${NC}  ${NC}"
    echo -e "${BLUE}│${NC} 2. ${YELLOW}Edit Accounts File${NC}      ${NC}"
    echo -e "${BLUE}│${NC} 3. ${CYAN}View Results${NC}    ${NC}"
    echo -e "${BLUE}│${NC} 4. ${PURPLE}View Logs${NC}     ${NC}"
    echo -e "${BLUE}│${NC} 5. ${RED}Clear All Data${NC}   ${NC}"
    echo -e "${BLUE}│${NC} 6. ${WHITE}Exit${NC}           ${NC}"
    echo -e "${BLUE}└───────────────────────────────────── ${NC}"
    echo ""
    echo -n "Select option [1-6]: "
}

# View results
view_results() {
    if [ -f "$RESULTS_FILE" ]; then
        echo -e "${CYAN}[*] Showing results (last 20 lines):${NC}"
        echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
        tail -n 20 "$RESULTS_FILE"
        echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
        echo ""
        echo -e "${YELLOW}[*] Full results in: $RESULTS_FILE${NC}"
    else
        echo -e "${RED}[!] No results file found${NC}"
    fi
    echo ""
    echo -n "Press Enter to continue..."
    read
}

# View logs
view_logs() {
    if [ -f "$LOG_FILE" ]; then
        echo -e "${PURPLE}[*] Showing logs (last 20 lines):${NC}"
        echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
        tail -n 20 "$LOG_FILE"
        echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
        echo ""
        echo -e "${YELLOW}[*] Full logs in: $LOG_FILE${NC}"
    else
        echo -e "${RED}[!] No log file found${NC}"
    fi
    echo ""
    echo -n "Press Enter to continue..."
    read
}

# Clear data
clear_data() {
    echo -e "${RED}[!] This will delete all results and logs${NC}"
    echo -n "Are you sure? [y/N]: "
    read confirm
    if [[ "$confirm" =~ ^[Yy]$ ]]; then
        rm -f "$RESULTS_FILE" "$LOG_FILE"
        echo -e "${GREEN}[✓] Data cleared${NC}"
    else
        echo -e "${YELLOW}[!] Cancelled${NC}"
    fi
    echo ""
    echo -n "Press Enter to continue..."
    read
}

# Main function
main() {
    # Check environment
    check_termux
    
    # Show banner
    show_banner
    
    # Setup
    create_config
    load_config
    install_dependencies
    create_sample_accounts
    
    # Main loop
    while true; do
        show_menu
        read choice
        
        case $choice in
            1)
                show_banner
                echo -e "${GREEN}[*] Starting account check...${NC}"
                echo ""
                process_accounts
                echo ""
                echo -n "Press Enter to continue..."
                read
                ;;
            2)
                show_banner
                if [ -f "$ACCOUNTS_FILE" ]; then
                    echo -e "${YELLOW}[*] Opening accounts file...${NC}"
                    echo -e "${CYAN}[*] Add your accounts in email:password format${NC}"
                    echo -e "${CYAN}[*] Press Ctrl+X to save and exit${NC}"
                    echo ""
                    sleep 2
                    nano "$ACCOUNTS_FILE"
                else
                    echo -e "${RED}[!] Accounts file not found${NC}"
                    echo -n "Press Enter to continue..."
                    read
                fi
                ;;
            3)
                show_banner
                view_results
                ;;
            4)
                show_banner
                view_logs
                ;;
            5)
                show_banner
                clear_data
                ;;
            6)
                echo -e "${GREEN}[✓] Goodbye!${NC}"
                exit 0
                ;;
            *)
                echo -e "${RED}[!] Invalid option${NC}"
                sleep 1
                ;;
        esac
    done
}

# Trap Ctrl+C
trap 'echo -e "\n${RED}[!] Script interrupted${NC}"; exit 1' INT

# Run main
main
