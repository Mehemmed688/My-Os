profile_myos() {
	profile_standard
	profile_abbrev="myos"
	title="MyOS"
	desc="Alpine + XFCE"
	arch="x86_64"
	kernel_flavors="lts"
	apks="$apks
	  openrc eudev eudev-openrc udev-init-scripts udev-init-scripts-openrc
	  dbus dbus-openrc elogind elogind-openrc polkit-elogind
	  xorg-server xf86-input-libinput mesa-dri-gallium
	  xfce4 xfce4-terminal lightdm lightdm-openrc lightdm-gtk-greeter
	  networkmanager networkmanager-wifi networkmanager-openrc
	  network-manager-applet wpa_supplicant wireless-regdb iw rfkill
	  linux-firmware font-dejavu firefox-esr"
	apkovl="genapkovl-myos.sh"
}
