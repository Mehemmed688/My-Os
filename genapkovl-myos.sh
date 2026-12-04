#!/bin/sh -e
HOSTNAME="$1"
[ -n "$HOSTNAME" ] || HOSTNAME=myos
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

rc_add() {
	mkdir -p "$tmp/etc/runlevels/$2"
	ln -sf "/etc/init.d/$1" "$tmp/etc/runlevels/$2/$1"
}

W="$tmp/usr/share/waterflow"
D="$W/disk"
X="$D/etc/skel/.config/xfce4/xfconf/xfce-perchannel-xml"
PL="$D/etc/skel/.config/xfce4/panel"

mkdir -p "$tmp/etc/apk" "$tmp/etc/local.d" "$tmp/usr/local/bin" \
	"$D/etc/NetworkManager" "$D/etc/sudoers.d" "$D/etc/local.d" \
	"$D/etc/lightdm" "$D/etc/udev/rules.d" "$D/etc/skel/.config/autostart" \
	"$X" "$PL/launcher-2" "$PL/launcher-3"
echo "waterflow" > "$tmp/etc/hostname"

cat > "$tmp/etc/apk/repositories" <<'EOF'
https://dl-cdn.alpinelinux.org/alpine/v3.20/main
https://dl-cdn.alpinelinux.org/alpine/v3.20/community
EOF

# ===== USB-də (quraşdırıcı) işləyən yüngül sistem =====
cat > "$tmp/etc/apk/world" <<'EOF'
alpine-base
openrc
eudev
udev-init-scripts
dialog
parted
e2fsprogs
dosfstools
util-linux
lsblk
sfdisk
grub
grub-bios
grub-efi
efibootmgr
alsa-utils
sox
pciutils
usbutils
EOF

# ===== Diskə quraşdırılan tam siyahı =====
cat > "$W/world-full" <<'EOF'
alpine-base
openrc
eudev
udev-init-scripts
dbus
elogind
polkit-elogind
xorg-server
xf86-input-libinput
mesa-dri-gallium
xfce4
xfce4-terminal
xfce4-whiskermenu-plugin
xfce4-notifyd
xfce4-power-manager
xfce4-screenshooter
xfce4-taskmanager
xfce4-xkb-plugin
thunar-volman
gvfs
udisks2
file-roller
lightdm
lightdm-gtk-greeter
networkmanager
networkmanager-wifi
networkmanager-cli
networkmanager-tui
network-manager-applet
wpa_supplicant
wireless-regdb
iw
b43-fwcutter
sudo
pciutils
usbutils
alsa-utils
sox
papirus-icon-theme
libreoffice
evince
thunderbird
ristretto
alpine-conf
e2fsprogs
dosfstools
parted
sfdisk
util-linux
lsblk
grub
grub-bios
grub-efi
efibootmgr
linux-firmware
font-dejavu
firefox-esr
EOF

# ===== USB inittab: quraşdırıcı tty1-də, təcili root terminal tty2-də =====
cat > "$tmp/etc/inittab" <<'EOF'
::sysinit:/usr/local/bin/waterflow-splash &
::sysinit:/sbin/openrc sysinit >/dev/null 2>&1
::sysinit:/sbin/openrc boot >/dev/null 2>&1
::wait:/sbin/openrc default >/dev/null 2>&1
tty2::respawn:/sbin/getty -n -l /bin/sh 38400 tty2
tty1::once:/usr/local/bin/waterflow-live
::ctrlaltdel:/sbin/reboot
::shutdown:/sbin/openrc shutdown >/dev/null 2>&1
EOF

# ===== Diskdə inittab =====
cat > "$D/etc/inittab" <<'EOF'
::sysinit:/usr/local/bin/waterflow-splash &
::sysinit:/sbin/openrc sysinit >/dev/null 2>&1
::sysinit:/sbin/openrc boot >/dev/null 2>&1
::wait:/sbin/openrc default >/dev/null 2>&1
tty2::respawn:/sbin/getty 38400 tty2
tty3::respawn:/sbin/getty 38400 tty3
::ctrlaltdel:/sbin/reboot
::shutdown:/sbin/openrc shutdown >/dev/null 2>&1
EOF

# ===== USB açılanda: animasiya, sonra quraşdırıcı =====
cat > "$tmp/usr/local/bin/waterflow-live" <<'EOF'
#!/bin/sh
export TERM=linux
rfkill unblock all 2>/dev/null || true
amixer -q sset Master 70% unmute 2>/dev/null || amixer -q sset PCM 70% unmute 2>/dev/null
/usr/local/bin/waterflow-bootanim
until /usr/local/bin/waterflow-setup; do
	dialog --backtitle "Waterflow Setup" --yes-label "Yenidən" --no-label "Söndür" \
		--yesno "Quraşdırma tamamlanmadı.\n\nYenidən cəhd edək?" 8 45 || { poweroff; exit 0; }
done
reboot
EOF

# ===== Diskdə açılış =====
cat > "$D/etc/local.d/waterflow.start" <<'EOF'
#!/bin/sh
rfkill unblock all 2>/dev/null || true
amixer -q sset Master 70% unmute 2>/dev/null || amixer -q sset PCM 70% unmute 2>/dev/null
/usr/local/bin/waterflow-bootanim
rc-service lightdm start
EOF

# ===== Diskdə sistem ayarları =====
cat > "$D/etc/sudoers.d/wheel" <<'EOF'
%wheel ALL=(ALL:ALL) ALL
EOF
chmod 440 "$D/etc/sudoers.d/wheel"

cat > "$D/etc/NetworkManager/NetworkManager.conf" <<'EOF'
[main]
dhcp=internal

[device]
wifi.backend=wpa_supplicant
EOF

cat > "$D/etc/lightdm/lightdm.conf" <<'EOF'
[Seat:*]
greeter-session=lightdm-gtk-greeter
greeter-hide-users=false
greeter-show-manual-login=false
allow-guest=false
user-session=xfce
EOF

cat > "$D/etc/lightdm/lightdm-gtk-greeter.conf" <<'EOF'
[greeter]
background=#0a3d91
theme-name=Adwaita
icon-theme-name=Papirus
font-name=DejaVu Sans 11
clock-format=%H:%M  %d.%m.%Y
position=50%,center
panel-position=bottom
indicators=~host;~spacer;~clock;~spacer;~language;~session;~power
EOF

cat > "$D/etc/udev/rules.d/99-waterflow-sound.rules" <<'EOF'
ACTION=="add", SUBSYSTEM=="usb", ENV{DEVTYPE}=="usb_device", RUN+="/bin/sh -c '[ $(cut -d. -f1 /proc/uptime) -gt 40 ] && /usr/local/bin/waterflow-sound usb-in'"
ACTION=="remove", SUBSYSTEM=="usb", ENV{DEVTYPE}=="usb_device", RUN+="/bin/sh -c '[ $(cut -d. -f1 /proc/uptime) -gt 40 ] && /usr/local/bin/waterflow-sound usb-out'"
EOF

# ===== Windows düzəni: taskbar =====
cat > "$X/xfce4-panel.xml" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<channel name="xfce4-panel" version="1.0">
  <property name="configver" type="int" value="2"/>
  <property name="panels" type="array">
    <value type="int" value="1"/>
    <property name="dark-mode" type="bool" value="true"/>
    <property name="panel-1" type="empty">
      <property name="position" type="string" value="p=10;x=0;y=0"/>
      <property name="length" type="uint" value="100"/>
      <property name="position-locked" type="bool" value="true"/>
      <property name="size" type="uint" value="44"/>
      <property name="icon-size" type="uint" value="24"/>
      <property name="plugin-ids" type="array">
        <value type="int" value="1"/>
        <value type="int" value="2"/>
        <value type="int" value="3"/>
        <value type="int" value="4"/>
        <value type="int" value="5"/>
        <value type="int" value="6"/>
        <value type="int" value="7"/>
        <value type="int" value="8"/>
        <value type="int" value="9"/>
        <value type="int" value="10"/>
        <value type="int" value="11"/>
      </property>
    </property>
  </property>
  <property name="plugins" type="empty">
    <property name="plugin-1" type="string" value="whiskermenu"/>
    <property name="plugin-2" type="string" value="launcher">
      <property name="items" type="array">
        <value type="string" value="files.desktop"/>
      </property>
    </property>
    <property name="plugin-3" type="string" value="launcher">
      <property name="items" type="array">
        <value type="string" value="web.desktop"/>
      </property>
    </property>
    <property name="plugin-4" type="string" value="tasklist">
      <property name="show-labels" type="bool" value="false"/>
      <property name="flat-buttons" type="bool" value="true"/>
      <property name="grouping" type="uint" value="1"/>
    </property>
    <property name="plugin-5" type="string" value="separator">
      <property name="style" type="uint" value="0"/>
      <property name="expand" type="bool" value="true"/>
    </property>
    <property name="plugin-6" type="string" value="systray">
      <property name="show-frame" type="bool" value="false"/>
    </property>
    <property name="plugin-7" type="string" value="xkb"/>
    <property name="plugin-8" type="string" value="power-manager-plugin"/>
    <property name="plugin-9" type="string" value="notification-plugin"/>
    <property name="plugin-10" type="string" value="clock">
      <property name="mode" type="uint" value="2"/>
      <property name="digital-layout" type="uint" value="3"/>
      <property name="digital-time-format" type="string" value="%H:%M"/>
      <property name="digital-date-format" type="string" value="%d.%m.%Y"/>
    </property>
    <property name="plugin-11" type="string" value="showdesktop"/>
  </property>
</channel>
EOF

cat > "$PL/whiskermenu-1.rc" <<'EOF'
[General]
button-icon=start-here
show-button-title=false
menu-width=520
menu-height=640
EOF

cat > "$PL/launcher-2/files.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=Fayllar
Exec=thunar
Icon=system-file-manager
EOF

cat > "$PL/launcher-3/web.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=Firefox
Exec=firefox
Icon=firefox
EOF

# ===== Windows düzəni: pəncərələr, tema, masaüstü ikonları, klaviatura =====
cat > "$X/xfwm4.xml" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<channel name="xfwm4" version="1.0">
  <property name="general" type="empty">
    <property name="theme" type="string" value="Default"/>
    <property name="button_layout" type="string" value="|HMC"/>
    <property name="title_alignment" type="string" value="left"/>
    <property name="use_compositing" type="bool" value="false"/>
    <property name="double_click_action" type="string" value="maximize"/>
    <property name="tile_on_move" type="bool" value="true"/>
  </property>
</channel>
EOF

cat > "$X/xsettings.xml" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<channel name="xsettings" version="1.0">
  <property name="Net" type="empty">
    <property name="ThemeName" type="string" value="Adwaita"/>
    <property name="IconThemeName" type="string" value="Papirus"/>
  </property>
  <property name="Gtk" type="empty">
    <property name="FontName" type="string" value="DejaVu Sans 10"/>
  </property>
</channel>
EOF

cat > "$X/xfce4-desktop.xml" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<channel name="xfce4-desktop" version="1.0">
  <property name="desktop-icons" type="empty">
    <property name="style" type="int" value="2"/>
    <property name="icon-size" type="uint" value="48"/>
    <property name="file-icons" type="empty">
      <property name="show-home" type="bool" value="true"/>
      <property name="show-filesystem" type="bool" value="false"/>
      <property name="show-trash" type="bool" value="true"/>
      <property name="show-removable" type="bool" value="true"/>
    </property>
  </property>
</channel>
EOF

cat > "$X/keyboard-layout.xml" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<channel name="keyboard-layout" version="1.0">
  <property name="Default" type="empty">
    <property name="XkbDisable" type="bool" value="false"/>
    <property name="XkbLayout" type="string" value="us,az,ru"/>
    <property name="XkbVariant" type="string" value=",,"/>
    <property name="XkbOptions" type="empty">
      <property name="Group" type="string" value="grp:alt_shift_toggle"/>
    </property>
  </property>
</channel>
EOF

cat > "$X/xfce4-keyboard-shortcuts.xml" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<channel name="xfce4-keyboard-shortcuts" version="1.0">
  <property name="commands" type="empty">
    <property name="custom" type="empty">
      <property name="Super_L" type="string" value="xfce4-popup-whiskermenu"/>
      <property name="&lt;Super&gt;e" type="string" value="thunar"/>
      <property name="&lt;Primary&gt;&lt;Shift&gt;Escape" type="string" value="xfce4-taskmanager"/>
      <property name="Print" type="string" value="xfce4-screenshooter"/>
      <property name="XF86AudioRaiseVolume" type="string" value="waterflow-vol up"/>
      <property name="XF86AudioLowerVolume" type="string" value="waterflow-vol down"/>
      <property name="XF86AudioMute" type="string" value="waterflow-vol mute"/>
      <property name="&lt;Primary&gt;&lt;Alt&gt;Up" type="string" value="waterflow-vol up"/>
      <property name="&lt;Primary&gt;&lt;Alt&gt;Down" type="string" value="waterflow-vol down"/>
      <property name="override" type="bool" value="true"/>
    </property>
  </property>
</channel>
EOF

cat > "$D/etc/skel/.config/autostart/waterflow-desktop.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=Waterflow Desktop
Exec=/usr/local/bin/waterflow-desktop
EOF

# ===== Skriptlər (USB-də və diskdə) =====
cat > "$tmp/usr/local/bin/waterflow-sound" <<'EOF'
#!/bin/sh
export AUDIODRIVER=alsa
b() { play -q -n synth "$1" sine "$2" gain -8 2>/dev/null; }
case "$1" in
  boot)     b 0.12 523; b 0.12 659; b 0.2 784 ;;
  usb-in)   b 0.08 660; b 0.1 990 ;;
  usb-out)  b 0.08 990; b 0.1 660 ;;
  vol-up)   b 0.05 1000 ;;
  vol-down) b 0.05 600 ;;
esac
exit 0
EOF

cat > "$tmp/usr/local/bin/waterflow-vol" <<'EOF'
#!/bin/sh
case "$1" in
  up)   a="5%+ unmute"; s=vol-up ;;
  down) a="5%- unmute"; s=vol-down ;;
  mute) a="toggle"; s=vol-down ;;
esac
amixer -q sset Master $a 2>/dev/null || amixer -q sset PCM $a 2>/dev/null
/usr/local/bin/waterflow-sound $s
EOF

cat > "$tmp/usr/local/bin/waterflow-splash" <<'EOF'
#!/bin/sh
T=/dev/tty1
echo $$ > /dev/waterflow-splash.pid
set -- $(stty size < $T 2>/dev/null)
R=${1:-25}; C=${2:-80}
exec awk -v R="$R" -v C="$C" 'BEGIN{
	srand(); ESC=sprintf("%c",27)
	printf "%s[?25l%s[2J%s[40m", ESC, ESC, ESC
	r=int(R/2); c=int((C-23)/2); if(c<1) c=1
	t="W a t e r f l o w"
	printf "%s[%d;%dH%s[1;36m%s", ESC, r+2, int((C-length(t))/2), ESC, t
	fflush()
	while(1){
		s=""
		for(i=0;i<23;i++) s=s int(rand()*2)
		printf "%s[%d;%dH%s[34m%s", ESC, r, c, ESC, s
		fflush(); system("sleep 0.15")
	}
}' > $T
EOF

cat > "$tmp/usr/local/bin/waterflow-bootanim" <<'EOF'
#!/bin/sh
T=/dev/tty1
[ -f /dev/waterflow-splash.pid ] && kill $(cat /dev/waterflow-splash.pid) 2>/dev/null
set -- $(stty size < $T 2>/dev/null)
R=${1:-25}; C=${2:-80}
/usr/local/bin/waterflow-sound boot &
awk -v R="$R" -v C="$C" '
function at(r,c){ return sprintf("%s[%d;%dH", ESC, r, c) }
function draw(top, col,   i,r,c,s,j){
	for(i=0;i<12;i++){
		r=top+i; if(r<1||r>R) continue
		c=cx-int(w[i]/2); s=""
		for(j=0;j<w[i];j++) s=s int(rand()*2)
		printf "%s%s[%sm%s", at(r,c), ESC, col, s
	}
}
function erase(top,   i,r,c,j,s){
	for(i=0;i<12;i++){
		r=top+i; if(r<1||r>R) continue
		c=cx-int(w[i]/2); s=""
		for(j=0;j<w[i];j++) s=s " "
		printf "%s%s", at(r,c), s
	}
}
function ring(r0, on, col,   a,x,y){
	for(a=0;a<6.2832;a+=0.05){
		x=cx+int(r0*2.2*cos(a)); y=cy+int(r0*sin(a))
		if(x<1||x>C||y<1||y>R) continue
		if(on) printf "%s%s[%sm%d", at(y,x), ESC, col, int(rand()*2)
		else printf "%s ", at(y,x)
	}
}
function nap(){ fflush(); system("sleep 0.05") }
BEGIN{
	srand()
	split("1 3 5 9 13 17 19 21 21 19 15 9", w0, " ")
	for(i=0;i<12;i++) w[i]=w0[i+1]
	ESC=sprintf("%c",27)
	cx=int(C/2); target=int(R/2)-6; if(target<1) target=1
	cy=target+6
	rmax=int(R/2)-1; if(rmax<9) rmax=9
	printf "%s[?25l%s[2J%s[40m", ESC, ESC, ESC
	top=-11; v=1
	while(top<target){
		erase(top); top+=int(v); v+=0.35
		if(top>target) top=target
		draw(top,"1;36"); nap()
	}
	for(k=8;k<=rmax+3;k++){
		if(k<=rmax) ring(k,1,"34")
		if(k-3>=8 && k-3<=rmax) ring(k-3,0,"")
		draw(target,(k%2)?"1;36":"1;37"); nap()
	}
	t="W a t e r f l o w"
	printf "%s%s[1;36m%s", at(cy+8,cx-int(length(t)/2)), ESC, t
	fflush(); system("sleep 1")
}' > $T 2>/dev/null
if [ $? -ne 0 ]; then
	printf '\033[2J\033[H\033[1;36m\n\n\n     W a t e r f l o w\n' > $T
	sleep 2
fi
printf '\033[?25h\033[0m\033[2J\033[H' > $T
EOF

cat > "$tmp/usr/local/bin/waterflow-desktop" <<'EOF'
#!/bin/sh
[ -e "$HOME/.config/waterflow-themed" ] && exit 0
sleep 4
for b in $(xfconf-query -c xfce4-desktop -l | grep 'workspace[0-9]*/last-image$' | sed 's|/last-image$||'); do
	xfconf-query -c xfce4-desktop -p $b/image-style -n -t int -s 0
	xfconf-query -c xfce4-desktop -p $b/color-style -n -t int -s 1
	xfconf-query -c xfce4-desktop -p $b/rgba1 -n -a -t double -s 0.00 -t double -s 0.20 -t double -s 0.55 -t double -s 1
	xfconf-query -c xfce4-desktop -p $b/rgba2 -n -a -t double -s 0.10 -t double -s 0.55 -t double -s 0.85 -t double -s 1
done
touch "$HOME/.config/waterflow-themed"
EOF

cat > "$tmp/usr/local/bin/waterflow-update" <<'EOF'
#!/bin/sh
[ "$(id -u)" = 0 ] || exec sudo "$0" "$@"
apk update && apk upgrade
EOF

cat > "$tmp/usr/local/bin/waterflow-wifi-fix" <<'EOF'
#!/bin/sh
# Broadcom BCM43xx üçün firmware (internet lazımdır, məs. telefon USB tethering)
[ "$(id -u)" = 0 ] || exec sudo "$0" "$@"
apk add b43-fwcutter
cd /tmp
wget https://downloads.openwrt.org/sources/broadcom-wl-5.100.138.tar.bz2 || { echo "Yüklənmədi."; exit 1; }
tar xjf broadcom-wl-5.100.138.tar.bz2
b43-fwcutter -w /lib/firmware broadcom-wl-5.100.138/linux/wl_apsta.o
modprobe -r b43; modprobe b43
echo "Hazırdır. Wi-Fi şəbəkələri: nmcli device wifi list"
EOF

# ===== Windows tipli quraşdırıcı ekranı =====
cat > "$tmp/usr/local/bin/waterflow-setup" <<'EOF'
#!/bin/sh
export TERM=linux
B="Waterflow Setup"
dialog --backtitle "$B" --title "Xoş gəldiniz" --msgbox "Waterflow quraşdırıcısına xoş gəldiniz.\n\nDavam üçün Enter basın." 9 50 || exit 1

U=""
for m in /media/*; do
	s=$(findmnt -n -o SOURCE "$m" 2>/dev/null) || continue
	U="$U $(echo "$s" | sed 's/p\{0,1\}[0-9]*$//')"
done
set -- $(lsblk -dnpo NAME,SIZE | grep -v -E '/(loop|sr|zram)' | awk -v u="$U" 'index(u,$1)==0')
[ $# -ge 2 ] || { dialog --backtitle "$B" --msgbox "Quraşdırmaq üçün disk tapılmadı." 7 45; exit 1; }
D=$(dialog --backtitle "$B" --title "Disk" --menu "Hansı diskə quraşdırılsın?\n(Diskdəki hər şey silinəcək)" 15 60 6 "$@" 3>&1 1>&2 2>&3) || exit 1

while :; do
	WF_USER=$(dialog --backtitle "$B" --title "İstifadəçi" --inputbox "İstifadəçi adı (kiçik latın hərfləri və rəqəmlər):" 9 55 3>&1 1>&2 2>&3) || exit 1
	case "$WF_USER" in
		""|root|admin|[0-9]*|*[!a-z0-9_]*)
			dialog --backtitle "$B" --msgbox "Yanlış ad. Kiçik latın hərfləri, rəqəm və _ işlət, hərflə başla, 'root' olmaz." 8 55
			continue ;;
	esac
	P1=$(dialog --backtitle "$B" --title "Parol" --insecure --passwordbox "Parol:" 9 50 3>&1 1>&2 2>&3) || exit 1
	P2=$(dialog --backtitle "$B" --title "Parol" --insecure --passwordbox "Parolu təkrar yaz:" 9 50 3>&1 1>&2 2>&3) || exit 1
	[ -n "$P1" ] && [ "$P1" = "$P2" ] && break
	dialog --backtitle "$B" --msgbox "Parollar boşdur və ya uyğun gəlmir." 7 45
done

dialog --backtitle "$B" --title "Təsdiq" --yesno "$D diskindəki BÜTÜN məlumat silinəcək.\nİstifadəçi: $WF_USER\n\nDavam edək?" 10 55 || exit 1

export WF_DISK="${D#/dev/}" WF_USER WF_PASS="$P1"
rm -f /tmp/wf.rc
( /usr/local/bin/waterflow-install; echo $? > /tmp/wf.rc ) 2>&1 | tee /tmp/wf.log | dialog --backtitle "$B" --title "Quraşdırılır (10-20 dəq.)" --progressbox 20 76
if [ "$(cat /tmp/wf.rc 2>/dev/null)" = 0 ]; then
	dialog --backtitle "$B" --title "Hazırdır" --msgbox "Quraşdırma bitdi.\n\nUSB-ni indi çıxarın, sonra Enter basın.\nKompüter yenidən başlayacaq." 10 50
else
	dialog --backtitle "$B" --title "XƏTA" --textbox /tmp/wf.log 22 78
	exit 1
fi
EOF

# ===== Diskə quraşdırıcı (setup tərəfindən çağırılır) =====
cat > "$tmp/usr/local/bin/waterflow-install" <<'EOF'
#!/bin/sh
set -e
DISK="/dev/${WF_DISK:?}"
: "${WF_USER:?}" "${WF_PASS:?}"
[ -b "$DISK" ] || { echo "Disk tapılmadı."; exit 1; }

case "$DISK" in
  *nvme*|*mmcblk*) P="${DISK}p" ;;
  *) P="$DISK" ;;
esac

echo ">> Disk bölünür..."
umount -R /mnt 2>/dev/null || true
swapoff -a 2>/dev/null || true
wipefs -a "$DISK"
dd if=/dev/zero of="$DISK" bs=1M count=4 2>/dev/null
if [ -d /sys/firmware/efi ]; then
	EFI=1
	parted -s "$DISK" mklabel gpt \
		mkpart esp fat32 1MiB 257MiB set 1 esp on \
		mkpart root ext4 257MiB 100%
	ESP="${P}1"; ROOTP="${P}2"
else
	EFI=0
	parted -s "$DISK" mklabel msdos \
		mkpart primary ext4 1MiB 100% set 1 boot on
	ROOTP="${P}1"
fi
partprobe "$DISK" 2>/dev/null || true
udevadm settle 2>/dev/null || true
sleep 3
[ -b "$ROOTP" ] || { echo "Bölmələr yaranmadı."; exit 1; }

echo ">> Format olunur..."
[ "$EFI" = 1 ] && mkfs.fat -F32 "$ESP"
mkfs.ext4 -F -L waterflow "$ROOTP"

mount "$ROOTP" /mnt
if [ "$EFI" = 1 ]; then
	mkdir -p /mnt/boot/efi
	mount "$ESP" /mnt/boot/efi
fi
[ "$(df -P /mnt | awk 'NR==2{print $1}')" = "$ROOTP" ] || {
	echo "/mnt diskə qoşulmadı, dayandırıram."; exit 1; }

echo ">> Proqramlar yazılır (10-20 dəqiqə)..."
mkdir -p /mnt/etc/apk
cp /etc/apk/repositories /mnt/etc/apk/repositories
WANT="$(cat /usr/share/waterflow/world-full) linux-lts mkinitfs"

# USB-də paket anbarını tap
REPO=""
for r in /media/*/apks; do [ -d "$r/x86_64" ] && REPO="$r" && break; done
if [ -z "$REPO" ]; then
	mkdir -p /tmp/src
	for dev in $(lsblk -lnpo NAME,TYPE | awk '$2=="part"||$2=="rom"{print $1}'); do
		[ "$dev" = "$ROOTP" ] && continue
		[ "$dev" = "${ESP:-none}" ] && continue
		mount -o ro "$dev" /tmp/src 2>/dev/null || continue
		if [ -d /tmp/src/apks/x86_64 ]; then REPO=/tmp/src/apks; break; fi
		umount /tmp/src
	done
fi

ONLINE=""
if [ -n "$REPO" ]; then
	echo ">> Paket anbarı: $REPO"
	APKA="--root /mnt --initdb --no-network --no-cache --allow-untrusted --keys-dir /etc/apk/keys --repositories-file /dev/null --repository $REPO"
	GOOD=""
	for p in $WANT; do
		if apk add $APKA --simulate "$p" >/dev/null 2>&1; then
			GOOD="$GOOD $p"
		else
			echo "!! USB-də tapılmadı, atlandı: $p"
		fi
	done
	apk add $APKA $GOOD || ONLINE=1
else
	echo "!! USB-də paket anbarı tapılmadı."
	ONLINE=1
fi

if [ -n "$ONLINE" ]; then
	echo ">> İnternetə qoşulur (Ethernet və ya telefon USB tethering)..."
	for i in $(ls /sys/class/net); do
		[ "$i" = lo ] && continue
		ip link set "$i" up 2>/dev/null || true
		udhcpc -i "$i" -n -q -t 4 >/dev/null 2>&1 && break
	done
	apk add --root /mnt --initdb --no-cache \
		--keys-dir /etc/apk/keys --repositories-file /etc/apk/repositories \
		$WANT
fi

mount --bind /dev /mnt/dev
mount -t proc proc /mnt/proc
mount -t sysfs sys /mnt/sys
cp /etc/resolv.conf /mnt/etc/resolv.conf 2>/dev/null || true

echo ">> Waterflow ayarları köçürülür..."
cp -a /usr/share/waterflow/disk/. /mnt/
cp /usr/local/bin/waterflow-* /mnt/usr/local/bin/
rm -f /mnt/usr/local/bin/waterflow-setup /mnt/usr/local/bin/waterflow-install /mnt/usr/local/bin/waterflow-live
chmod +x /mnt/usr/local/bin/waterflow-* /mnt/etc/local.d/waterflow.start
echo "waterflow" > /mnt/etc/hostname

echo ">> İstifadəçi yaradılır..."
chroot /mnt adduser -D -s /bin/sh "$WF_USER"
printf '%s:%s\n' "$WF_USER" "$WF_PASS" | chroot /mnt chpasswd
for g in wheel video input audio netdev; do chroot /mnt addgroup "$WF_USER" $g 2>/dev/null || true; done
cp -a /mnt/etc/skel/. "/mnt/home/$WF_USER/"
chroot /mnt chown -R "$WF_USER:$WF_USER" "/home/$WF_USER"
chroot /mnt passwd -l root >/dev/null 2>&1 || true

RU=$(blkid -s UUID -o value "$ROOTP")
echo "UUID=$RU / ext4 defaults,noatime 0 1" > /mnt/etc/fstab
if [ "$EFI" = 1 ]; then
	EU=$(blkid -s UUID -o value "$ESP")
	echo "UUID=$EU /boot/efi vfat defaults 0 2" >> /mnt/etc/fstab
fi

for s in devfs dmesg udev udev-trigger hwdrivers; do chroot /mnt rc-update add $s sysinit 2>/dev/null || true; done
for s in modules sysctl hostname bootmisc syslog root localmount cgroups; do chroot /mnt rc-update add $s boot 2>/dev/null || true; done
for s in dbus elogind networkmanager alsa local; do chroot /mnt rc-update add $s default 2>/dev/null || true; done

echo ">> Yükləyici qurulur..."
mkdir -p /mnt/etc/mkinitfs /mnt/etc/default
echo 'features="ata base ide scsi usb virtio ext4 nvme"' > /mnt/etc/mkinitfs/mkinitfs.conf
cat > /mnt/etc/default/grub <<GRUBCFG
GRUB_TIMEOUT=0
GRUB_TIMEOUT_STYLE=hidden
GRUB_DISABLE_OS_PROBER=true
GRUB_CMDLINE_LINUX_DEFAULT="modules=sd-mod,usb-storage,ext4 rootfstype=ext4 quiet loglevel=0 vt.global_cursor_default=0"
GRUBCFG

KVER=$(ls /mnt/lib/modules | head -1)
[ -n "$KVER" ] || { echo "Kernel tapılmadı."; exit 1; }
chroot /mnt mkinitfs "$KVER"

if [ "$EFI" = 1 ]; then
	mkdir -p /mnt/sys/firmware/efi/efivars
	mount -t efivarfs efivarfs /mnt/sys/firmware/efi/efivars 2>/dev/null || true
	chroot /mnt grub-install --target=x86_64-efi --efi-directory=/boot/efi --removable
else
	chroot /mnt grub-install --target=i386-pc "$DISK"
fi
chroot /mnt grub-mkconfig -o /boot/grub/grub.cfg
grep -q vmlinuz /mnt/boot/grub/grub.cfg || { echo "grub.cfg-də kernel yoxdur."; exit 1; }

umount /mnt/sys/firmware/efi/efivars 2>/dev/null || true
umount -R /mnt
sync
echo "Hazırdır."
EOF

chmod +x "$tmp/usr/local/bin/"* "$D/etc/local.d/waterflow.start"

# ===== USB runlevel-ləri =====
for s in devfs dmesg udev udev-trigger hwdrivers modloop; do rc_add $s sysinit; done
for s in modules sysctl hostname bootmisc syslog; do rc_add $s boot; done
for s in alsa; do rc_add $s default; done
for s in mount-ro killprocs savecache; do rc_add $s shutdown; done

tar -c -C "$tmp" etc usr | gzip -9n > "$HOSTNAME.apkovl.tar.gz"
