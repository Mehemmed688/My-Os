#!/bin/sh -e
HOSTNAME="$1"
[ -n "$HOSTNAME" ] || HOSTNAME=myos
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

rc_add() {
	mkdir -p "$tmp/etc/runlevels/$2"
	ln -sf "/etc/init.d/$1" "$tmp/etc/runlevels/$2/$1"
}

mkdir -p "$tmp/etc/apk" "$tmp/etc/local.d" "$tmp/etc/lightdm" \
	"$tmp/etc/sudoers.d" "$tmp/etc/NetworkManager" \
	"$tmp/usr/local/bin" "$tmp/etc/udev/rules.d" \
	"$tmp/etc/skel/.config/autostart" "$tmp/etc/skel/Desktop" \
	"$tmp/etc/skel/.config/xfce4/xfconf/xfce-perchannel-xml"
echo "waterflow" > "$tmp/etc/hostname"

cat > "$tmp/etc/apk/repositories" <<EOF
https://dl-cdn.alpinelinux.org/alpine/v3.20/main
https://dl-cdn.alpinelinux.org/alpine/v3.20/community
EOF

cat > "$tmp/etc/apk/world" <<EOF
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
syslinux
grub
grub-bios
grub-efi
efibootmgr
linux-firmware
font-dejavu
firefox-esr
EOF

cat > "$tmp/etc/sudoers.d/wheel" <<EOF
%wheel ALL=(ALL) NOPASSWD: ALL
EOF
chmod 440 "$tmp/etc/sudoers.d/wheel"

cat > "$tmp/etc/NetworkManager/NetworkManager.conf" <<EOF
[main]
dhcp=internal

[device]
wifi.backend=wpa_supplicant
EOF

cat > "$tmp/etc/local.d/user.start" <<'EOF'
#!/bin/sh
id user >/dev/null 2>&1 || {
	adduser -D -s /bin/sh user
	echo "user:user" | chpasswd
	echo "root:root" | chpasswd
	for g in wheel video input audio netdev; do addgroup user $g 2>/dev/null; done
}
rfkill unblock all 2>/dev/null || true
amixer -q sset Master 70% unmute 2>/dev/null || amixer -q sset PCM 70% unmute 2>/dev/null
/usr/local/bin/waterflow-bootanim
rc-service lightdm start
EOF
chmod +x "$tmp/etc/local.d/user.start"

# --- giriş ekranı (istifadəçi adı + parol) ---
cat > "$tmp/etc/lightdm/lightdm.conf" <<EOF
[Seat:*]
greeter-session=lightdm-gtk-greeter
greeter-hide-users=true
greeter-show-manual-login=true
allow-guest=false
user-session=xfce
EOF

cat > "$tmp/etc/lightdm/lightdm-gtk-greeter.conf" <<'EOF'
[greeter]
background=#0a1230
theme-name=Adwaita-dark
icon-theme-name=Papirus-Dark
font-name=DejaVu Sans 11
clock-format=%H:%M  %d.%m.%Y
position=50%,center
panel-position=bottom
indicators=~host;~spacer;~clock;~spacer;~session;~power
hide-user-image=true
EOF
# --- OpenRC splash: yazılar gizlənir ---
cat > "$tmp/etc/inittab" <<'EOF'
::sysinit:/usr/local/bin/waterflow-splash &
::sysinit:/sbin/openrc sysinit >/dev/null 2>&1
::sysinit:/sbin/openrc boot >/dev/null 2>&1
::wait:/sbin/openrc default >/dev/null 2>&1
tty2::respawn:/sbin/getty 38400 tty2
tty3::respawn:/sbin/getty 38400 tty3
::ctrlaltdel:/sbin/reboot
::shutdown:/sbin/openrc shutdown >/dev/null 2>&1
EOF

cat > "$tmp/usr/local/bin/waterflow-splash" <<'EOF'
#!/bin/sh
T=/dev/tty1
[ -f /dev/waterflow-splash.pid ] && kill $(cat /dev/waterflow-splash.pid) 2>/dev/null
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

# --- səs effektləri ---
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

cat > "$tmp/etc/udev/rules.d/99-waterflow-sound.rules" <<'EOF'
ACTION=="add", SUBSYSTEM=="usb", ENV{DEVTYPE}=="usb_device", RUN+="/bin/sh -c '[ $(cut -d. -f1 /proc/uptime) -gt 40 ] && /usr/local/bin/waterflow-sound usb-in'"
ACTION=="remove", SUBSYSTEM=="usb", ENV{DEVTYPE}=="usb_device", RUN+="/bin/sh -c '[ $(cut -d. -f1 /proc/uptime) -gt 40 ] && /usr/local/bin/waterflow-sound usb-out'"
EOF

cat > "$tmp/etc/skel/.config/xfce4/xfconf/xfce-perchannel-xml/xfce4-keyboard-shortcuts.xml" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<channel name="xfce4-keyboard-shortcuts" version="1.0">
  <property name="commands" type="empty">
    <property name="custom" type="empty">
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

# --- açılış animasiyası (su damcısı) ---
cat > "$tmp/usr/local/bin/waterflow-bootanim" <<'EOF'
#!/bin/sh
T=/dev/tty1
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
function erase(top,   i,r,c){
	for(i=0;i<12;i++){
		r=top+i; if(r<1||r>R) continue
		c=cx-int(w[i]/2)
		printf "%s%s", at(r,c), sprintf("%*s", w[i], "")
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
}' > $T
printf '\033[?25h\033[0m\033[2J\033[H' > $T
EOF

# --- desktop görünüşü ---
cat > "$tmp/usr/local/bin/waterflow-desktop" <<'EOF'
#!/bin/sh
[ -e "$HOME/.config/waterflow-themed" ] && exit 0
sleep 4
xfconf-query -c xsettings -p /Net/ThemeName -n -t string -s Adwaita-dark
xfconf-query -c xsettings -p /Net/IconThemeName -n -t string -s Papirus-Dark
for b in $(xfconf-query -c xfce4-desktop -l | grep 'workspace[0-9]*/last-image$' | sed 's|/last-image$||'); do
	xfconf-query -c xfce4-desktop -p $b/image-style -n -t int -s 0
	xfconf-query -c xfce4-desktop -p $b/color-style -n -t int -s 1
	xfconf-query -c xfce4-desktop -p $b/rgba1 -n -a -t double -s 0.04 -t double -s 0.07 -t double -s 0.18 -t double -s 1
	xfconf-query -c xfce4-desktop -p $b/rgba2 -n -a -t double -s 0.10 -t double -s 0.45 -t double -s 0.55 -t double -s 1
done
touch "$HOME/.config/waterflow-themed"
EOF

cat > "$tmp/etc/skel/.config/autostart/waterflow-desktop.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=Waterflow Desktop
Exec=/usr/local/bin/waterflow-desktop
EOF

# --- yeniləmə ---
cat > "$tmp/usr/local/bin/waterflow-update" <<'EOF'
#!/bin/sh
[ "$(id -u)" = 0 ] || exec sudo "$0" "$@"
URL="https://github.com/GITHUB_ADIN/My-Os/releases/latest/download/waterflow-overlay.tar.gz"
echo ">> Sistem paketləri yenilənir..."
apk update && apk upgrade
echo ">> Waterflow yeniliyi yoxlanır..."
f=$(mktemp)
if wget -q -O "$f" "$URL"; then
	tar -xzf "$f" -C / && echo "Waterflow yeniləndi."
else
	echo "Waterflow yeniliyi yüklənmədi."
fi
rm -f "$f"
EOF

# --- diskə quraşdırıcı ---
cat > "$tmp/usr/local/bin/waterflow-install" <<'EOF'
#!/bin/sh
[ "$(id -u)" = 0 ] || exec sudo "$0" "$@"
set -e
trap 'rc=$?; [ $rc -ne 0 ] && { echo; echo "XƏTA (kod $rc). Bağlamaq üçün Enter bas."; read x; }' EXIT

echo "=== Waterflow disk quraşdırması ==="
ping -c1 -W3 dl-cdn.alpinelinux.org >/dev/null 2>&1 || {
	echo "İnternet yoxdur. Əvvəl Wi-Fi-a qoşul (nmtui)."; exit 1; }
echo
lsblk -d -o NAME,SIZE,MODEL | grep -v -E '^(loop|sr|zram)'
echo
printf 'Hansı diskə quraşdırılsın? (məs: sda, nvme0n1): '
read d
DISK="/dev/$d"
[ -b "$DISK" ] || { echo "Disk tapılmadı."; exit 1; }
printf '%s diskindəki BÜTÜN məlumat silinəcək. Davam üçün YES yaz: ' "$DISK"
read a
[ "$a" = "YES" ] || { echo "Ləğv edildi."; exit 1; }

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
	echo "/mnt diskə qoşulmadı, dayandırıram (RAM-a yazmasın)."; exit 1; }

echo ">> Proqramlar diskə yüklənir (10-20 dəqiqə çəkə bilər)..."
mkdir -p /mnt/etc/apk
cp /etc/apk/repositories /mnt/etc/apk/repositories
apk add --root /mnt --initdb --no-cache \
	--keys-dir /etc/apk/keys --repositories-file /etc/apk/repositories \
	$(cat /etc/apk/world) linux-lts mkinitfs

mount --bind /dev /mnt/dev
mount -t proc proc /mnt/proc
mount -t sysfs sys /mnt/sys
cp /etc/resolv.conf /mnt/etc/resolv.conf

echo ">> Waterflow ayarları köçürülür..."
tar -C / -cf - etc/inittab etc/hostname etc/sudoers.d etc/NetworkManager etc/local.d \
	etc/lightdm etc/udev/rules.d/99-waterflow-sound.rules etc/skel usr/local/bin \
	| tar -C /mnt -xf -

RU=$(blkid -s UUID -o value "$ROOTP")
echo "UUID=$RU / ext4 defaults,noatime 0 1" > /mnt/etc/fstab
if [ "$EFI" = 1 ]; then
	EU=$(blkid -s UUID -o value "$ESP")
	echo "UUID=$EU /boot/efi vfat defaults 0 2" >> /mnt/etc/fstab
fi

for s in devfs dmesg udev udev-trigger hwdrivers; do chroot /mnt rc-update add $s sysinit 2>/dev/null || true; done
for s in modules sysctl hostname bootmisc syslog root localmount; do chroot /mnt rc-update add $s boot 2>/dev/null || true; done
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
echo
echo "Hazırdır! USB-ni çıxar və 'poweroff' yaz, sonra laptopu aç."
echo "Giriş: user / user (root / root). Şifrələri dəyiş: passwd"
EOF

cat > "$tmp/etc/skel/Desktop/install.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=Waterflow-u diskə quraşdır
Exec=xfce4-terminal --hold -e "sudo /usr/local/bin/waterflow-install"
Terminal=false
Icon=system-software-install
EOF

chmod +x "$tmp/usr/local/bin/waterflow-sound" "$tmp/usr/local/bin/waterflow-vol" \
	"$tmp/usr/local/bin/waterflow-bootanim" "$tmp/usr/local/bin/waterflow-desktop" \
	"$tmp/usr/local/bin/waterflow-install" "$tmp/usr/local/bin/waterflow-update" \
	"$tmp/etc/skel/Desktop/install.desktop" "$tmp/usr/local/bin/waterflow-splash"

for s in devfs dmesg udev udev-trigger hwdrivers modloop; do rc_add $s sysinit; done
for s in modules sysctl hostname bootmisc syslog; do rc_add $s boot; done
for s in dbus elogind networkmanager alsa local; do rc_add $s default; done
for s in mount-ro killprocs savecache; do rc_add $s shutdown; done

tar -c -C "$tmp" etc usr | gzip -9n > "$HOSTNAME.apkovl.tar.gz"
