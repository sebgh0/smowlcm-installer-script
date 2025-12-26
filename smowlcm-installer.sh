#!/bin/bash
set -euo pipefail

# ===== Colores =====
Red="\033[0;31m"
Green="\033[0;32m"
Cyan="\033[0;36m"
Bold="\033[1m"
Color_Off="\033[0m"

APP="smowlcm"
APP_NAME="Smowl CM"

INSTALL_LIB="/usr/lib/$APP"
SHARE_BASE="/usr/share"

USAGE_MESSAGE="Usage: $0 [OPTIONS]

Install Smowl CM from .deb on non-Debian systems

 -d, --directory   Directory where the .deb is located
 -h, --help        Show this help message
 --uninstall       Uninstall Smowl CM
"

trap 'rm -rf smowl_extract' EXIT

# ===== Uninstall =====
uninstall() {
  echo -e "${Red}${Bold}Uninstalling $APP_NAME...${Color_Off}"

  sudo rm -rf "$INSTALL_LIB"
  sudo rm -f /usr/share/applications/*smowl*
  sudo rm -rf /usr/share/icons/*smowl*

  sudo update-desktop-database 2>/dev/null || true
  sudo gtk-update-icon-cache -t --force /usr/share/icons 2>/dev/null || true

  echo -e "${Green}$APP_NAME uninstalled.${Color_Off}"
  exit 0
}

# ===== Install =====
install() {
  echo -e "${Green}${Bold}Installing $APP_NAME...${Color_Off}"

  mkdir -p smowl_extract
  cd smowl_extract

  ar -x "$selected_installer"
  tar -xf data.tar.*

  # === Binario y librerías (layout Debian real) ===
  sudo mkdir -p "$INSTALL_LIB"
  sudo cp -r usr/lib/$APP/* "$INSTALL_LIB/"
  sudo chmod +x "$INSTALL_LIB/SmowlCM"

  # === Recursos EXACTOS a /usr/share ===
  sudo cp -r usr/share/* /usr/share/

  # === Arreglar .desktop ===
  DESKTOP="/usr/share/applications/smowlcm.desktop"

  if [ ! -f "$DESKTOP" ]; then
    echo -e "${Red}ERROR: smowlcm.desktop not found${Color_Off}"
    exit 1
  fi

  sudo sed -i 's|^Exec=.*|Exec=/usr/lib/smowlcm/SmowlCM %U|' "$DESKTOP"
  sudo sed -i 's|^MimeType=.*|MimeType=x-scheme-handler/smowlcm;|' "$DESKTOP"

  # === Registrar protocolo smowlcm:// ===
  xdg-mime default smowlcm.desktop x-scheme-handler/smowlcm

  # === Actualizar caches ===
  sudo update-desktop-database 2>/dev/null || true
  sudo gtk-update-icon-cache -t --force /usr/share/icons 2>/dev/null || true

  # === Comprobar librerías ===
  echo
  echo -e "${Cyan}${Bold}Checking dynamic libraries:${Color_Off}"
  ldd "$INSTALL_LIB/SmowlCM" | grep "not found" || echo "OK: no missing libraries"

  # === Chromium sandbox (obligatorio) ===
  if [ -f "$INSTALL_LIB/chrome-sandbox" ]; then
    sudo chown root:root "$INSTALL_LIB/chrome-sandbox"
    sudo chmod 4755 "$INSTALL_LIB/chrome-sandbox"
  fi

  echo
  echo -e "${Green}${Bold}Installation complete.${Color_Off}"
  echo "Test with:"
  echo "  xdg-open \"smowlcm://test\""
  exit 0
}

# ===== Locate installer =====
locate_installer() {
  installers=()
  c=1

  echo -e "${Cyan}${Bold}Searching for Smowl .deb...${Color_Off}"

  while IFS= read -r f; do
    installers[$c]="$f"
    ((c++))
  done < <(find "${installer_search_path:-$HOME}" -type f -iname "*Smowl*.deb")

  if [ "${#installers[@]}" -eq 0 ]; then
    echo -e "${Red}No Smowl .deb found.${Color_Off}"
    exit 1
  elif [ "${#installers[@]}" -eq 1 ]; then
    selected_installer="${installers[1]}"
  else
    echo -e "${Bold}Multiple installers found:${Color_Off}"
    select opt in "${installers[@]}"; do
      selected_installer="$opt"
      break
    done
  fi

  echo -e "${Green}Selected:${Color_Off} $selected_installer"
  sleep 1
  install
}

# ===== Args =====
case "${1:-}" in
  -h|--help)
    echo "$USAGE_MESSAGE"
    exit 0
    ;;
  -d|--directory)
    installer_search_path="$2"
    locate_installer
    ;;
  --uninstall)
    uninstall
    ;;
  "")
    locate_installer
    ;;
  *)
    echo "$USAGE_MESSAGE"
    exit 1
    ;;
esac
