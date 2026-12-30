#!/bin/bash

# Colors
CYAN='\033[0;36m'
YELLOW='\033[1;33m'
GREEN='\033[0;32m'
RED='\033[0;31m'
NC='\033[0m' # No Color

show_menu() {
    clear
    echo -e "${CYAN}==========================================${NC}"
    echo -e "${YELLOW}    Gurbani Sagar - Build & Deploy Menu   ${NC}"
    echo -e "${CYAN}==========================================${NC}"
    echo -e "${GREEN}1. Clean & Fetch Dependencies (flutter clean & pub get)${NC}"
    echo -e "${GREEN}2. Build Shareable Android APK (.apk)${NC}"
    echo -e "${GREEN}3. Build Web & Deploy to Firebase Hosting${NC}"
    echo -e "${GREEN}4. Build Play Store App Bundle (.aab)${NC}"
    echo -e "${GREEN}5. Fast test build on connected phone (smooth like release, keeps app data)${NC}"
    echo -e "${RED}6. Exit${NC}"
    echo -e "${CYAN}==========================================${NC}"
}

auto_increment_version() {
    version_line=$(grep "^version:" pubspec.yaml)
    if [[ $version_line =~ version:[[:space:]]*([0-9]+\.[0-9]+\.[0-9]+)\+([0-9]+) ]]; then
        version_name="${BASH_REMATCH[1]}"
        version_code="${BASH_REMATCH[2]}"
        new_version_code=$((version_code + 1))

        echo -e "\n${YELLOW}Current version: ${version_name}+${version_code}${NC}"
        read -p "Increment version code to ${version_name}+${new_version_code}? [y/N]: " inc_choice

        if [[ "$inc_choice" =~ ^[Yy]$ ]]; then
            if [[ "$OSTYPE" == "darwin"* ]]; then
                sed -i '' "s/^version:.*/version: ${version_name}+${new_version_code}/" pubspec.yaml
            else
                sed -i "s/^version:.*/version: ${version_name}+${new_version_code}/" pubspec.yaml
            fi
            echo -e "${GREEN}Version code incremented to ${version_name}+${new_version_code}${NC}"
        else
            echo -e "${CYAN}Keeping current version code ${version_name}+${version_code}${NC}"
        fi
    fi
}

run_clean_and_pub_get() {
    echo -e "\n${CYAN}[1/2] Running 'flutter clean'...${NC}"
    flutter clean
    if [ $? -ne 0 ]; then
        echo -e "${RED}Failed to clean flutter project.${NC}"
        return 1
    fi

    echo -e "\n${CYAN}[2/2] Running 'flutter pub get'...${NC}"
    flutter pub get
    if [ $? -ne 0 ]; then
        echo -e "${RED}Failed to get pub dependencies.${NC}"
        return 1
    fi

    echo -e "\n${GREEN}Successfully cleaned and fetched dependencies!${NC}"
    return 0
}

# Profile APK: compiled ahead of time like a release build (smooth, unlike debug), but
# signed with the same debug key as Android Studio builds, so `adb install -r` replaces
# the app on the phone and keeps its data (downloaded databases, trackers, Prakarans).
# Never uninstalls: if the phone has the Play Store / release version (other key), it stops.
install_profile_on_phone() {
    local devices serial
    devices=$(adb devices | awk 'NR>1 && $2=="device" {print $1}')
    if [ -z "$devices" ]; then
        echo -e "\n${RED}No phone connected (adb devices is empty). Connect it with USB debugging on.${NC}"
        return 1
    fi
    if [ "$(echo "$devices" | wc -l | tr -d ' ')" -gt 1 ]; then
        echo -e "\n${YELLOW}Connected phones:${NC}"; echo "$devices"
        read -p "Serial to use: " serial
    else
        serial="$devices"
    fi
    echo -e "\n${CYAN}Building fast test APK (profile)...${NC}"
    flutter build apk --profile --target-platform android-arm64 -t lib/main.dart || return 1
    echo -e "\n${CYAN}Installing on $serial (keeps app data)...${NC}"
    local out
    out=$(adb -s "$serial" install -r build/app/outputs/flutter-apk/app-profile.apk 2>&1)
    echo "$out" | tail -1
    if ! echo "$out" | grep -q Success; then
        echo -e "${RED}Not installed. If it says UPDATE_INCOMPATIBLE, the phone has the Play Store/release version${NC}"
        echo -e "${RED}(different signing key). Uninstalling it would delete its data, so this script doesn't.${NC}"
        return 1
    fi
    adb -s "$serial" shell monkey -p com.gurbani.search -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
    echo -e "\n${GREEN}Installed and opened on the phone.${NC}"
}

pause_console() {
    echo -e "\nPress Enter to return to menu..."
    read -r
}

while true; do
    show_menu
    read -p "Select an option (1-6): " choice

    case $choice in
        1)
            run_clean_and_pub_get
            pause_console
            ;;
        2)
            auto_increment_version
            if run_clean_and_pub_get; then
                echo -e "\n${CYAN}Building Shareable Android Release APK (.apk)...${NC}"
                flutter build apk --release
                if [ $? -eq 0 ]; then
                    echo -e "\n${GREEN}Shareable APK built successfully!${NC}"
                    echo -e "${YELLOW}Location: build/app/outputs/flutter-apk/app-release.apk${NC}"
                else
                    echo -e "\n${RED}Failed to build APK.${NC}"
                fi
            fi
            pause_console
            ;;
        3)
            if run_clean_and_pub_get; then
                echo -e "\n${CYAN}Building Web App for Firebase Hosting...${NC}"
                # Bani pages + robots.txt + sitemap.xml for search engines (bin/build_seo_pages.dart).
                flutter build web && dart run bin/build_seo_pages.dart build/web
                if [ $? -eq 0 ]; then
                    echo -e "\n${CYAN}Deploying to Firebase Hosting...${NC}"
                    firebase deploy --only hosting
                    if [ $? -eq 0 ]; then
                        echo -e "\n${GREEN}Successfully deployed to Firebase Hosting!${NC}"
                    else
                        echo -e "\n${RED}Firebase deployment failed.${NC}"
                    fi
                else
                    echo -e "\n${RED}Failed to build Web App.${NC}"
                fi
            fi
            pause_console
            ;;
        4)
            auto_increment_version
            if run_clean_and_pub_get; then
                echo -e "\n${CYAN}Building Play Store Android App Bundle (.aab)...${NC}"
                flutter build appbundle --release
                if [ $? -eq 0 ]; then
                    echo -e "\n${GREEN}Play Store App Bundle (.aab) built successfully!${NC}"
                    echo -e "${YELLOW}Location: build/app/outputs/bundle/release/app-release.aab${NC}"
                else
                    echo -e "\n${RED}Failed to build App Bundle.${NC}"
                fi
            fi
            pause_console
            ;;
        5)
            install_profile_on_phone
            pause_console
            ;;
        6)
            echo -e "\n${YELLOW}Exiting menu. Waheguru Ji Ka Khalsa, Waheguru Ji Ki Fateh!${NC}\n"
            exit 0
            ;;
        *)
            echo -e "\n${RED}Invalid choice. Please select an option between 1 and 6.${NC}"
            sleep 1
            ;;
    esac
done
