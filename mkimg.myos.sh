profile_myos() {
	profile_standard
	profile_abbrev="myos"
	title="MyOS"
	desc="Alpine + XFCE"
	arch="x86_64"
	kernel_flavors="lts"
	kernel_cmdline="quiet loglevel=0 vt.global_cursor_default=0"
	apks="$apks 
	  openrc eudev eudev-openrc udev-init-scripts udev-init-scripts-openrc
	  dbus dbus-openrc elogind elogind-openrc polkit-elogind
	  xorg-server xf86-input-libinput mesa-dri-gallium
	  xfce4 xfce4-terminal lightdm lightdm-openrc lightdm-gtk-greeter
	  networkmanager networkmanager-wifi networkmanager-openrc
	  networkmanager-cli networkmanager-tui
	  network-manager-applet wpa_supplicant wireless-regdb iw
	  sudo pciutils usbutils
	  alsa-utils alsa-utils-openrc sox papirus-icon-theme
	  libreoffice evince thunderbird ristretto
	  alpine-conf e2fsprogs dosfstools parted sfdisk util-linux lsblk syslinux grub grub-bios grub-efi efibootmgr
	  linux-firmware font-dejavu firefox-esr"
	apkovl="genapkovl-myos.sh"
}
