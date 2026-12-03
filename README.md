# 🌊 Waterflow OS

**Waterflow OS**, **Alpine Linux** bazası üzərində qurulmuş ultra-yüngül, sürətli və resurslara qənaət edən xüsusi əməliyyat sistemidir (Custom Linux Distribution). 

Əsas məqsədi **köhnə və zəif texniki göstəricilərə malik kompüterləri yenidən canlandırmaq**, onları **ofis** və **təhsil** müəssisələrində sürətli, təhlükəsiz və stabil iş mühitinə çevirməkdir.

## 🎯 Niyə Waterflow OS?

* **♻️ Köhnə Sistemlərin Canlandırılması:** Minimal RAM və prosessor (CPU) tələbləri sayəsində illər əvvəl istehsal olunmuş avadanlıqlarda belə donmadan və yüksək sürətlə işləyir.
* **🏢 Ofis Mühiti üçün İdeal:** Sənədlərlə iş, internet brauzinq, elektron poçt və gündəlik ofis tapşırıqları üçün lazım olan sabit və təmiz iş mühiti təqdim edir.
* **🎓 Təhsil Sektoruna Uyğun:** Məktəblər, universitetlər və kompüter laboratoriyaları üçün əlavə lisenziya xərci olmadan, sürətli yüklənən və asan idarə olunan sistem həllidir.
* **⚡ Alpine Linux Gücü:** Yüksək təhlükəsizlik, kiçik disk həcmi və sürətli paket idarəetməsi (`apk`).
* **🤖 Avtomatlaşdırılmış ISO Yığılması:** GitHub Actions (`build.yml`) vasitəsilə kodda edilən hər bir yenilikdən sonra avtomatik olaraq boot edilə bilən `.iso` faylı yaradılır.

## 📂 Layihənin Strukturu

```text
My-Os/
├── .github/
│   └── workflows/
│       └── build.yml        # GitHub Actions vasitəsilə avtomatik ISO yığılması (CI/CD)
├── genapkovl-myos.sh        # Waterflow OS konfiqurasiyası, paketlər və sistem tənzimləmələri
├── mkimg.myos.sh            # Alpine Linux əsaslı ISO profili və imic yaratma skripti
└── README.md                # Layihə haqqında sənədləşmə
```

## 🛠️ Lokal Mühitdə Yığılması (Build)

Öz kompüterinizdə **Waterflow OS** ISO imicini yaratmaq üçün **Alpine Linux** mühitinə və `alpine-sdk` paketlərinə ehtiyacınız var.

### 1. Tələb olunan paketlərin quraşdırılması

Alpine Linux sistemində terminalı açın və aşağıdakı əmri icra edin:

```bash
apk add alpine-sdk build-base apk-tools alpine-conf busybox fakeroot syslinux xorriso squashfs-tools sudo
```

### 2. `aports` repozitoriyasının klonlanması

```bash
git clone --depth=1 https://gitlab.alpinelinux.org/alpine/aports.git
```

### 3. Waterflow OS skriptlərinin inteqrasiyası

Bu repozitoriyadakı skriptləri `aports/scripts/` qovluğuna kopyalayın və icra hüququ verin:

```bash
git clone https://github.com/Mehemmed688/My-Os.git
cp My-Os/mkimg.myos.sh My-Os/genapkovl-myos.sh aports/scripts/
chmod +x aports/scripts/mkimg.myos.sh aports/scripts/genapkovl-myos.sh
```

### 4. ISO faylının yaradılması

```bash
cd aports/scripts
sh mkimage.sh --tag edge \
    --outdir ~/iso \
    --arch x86_64 \
    --repository https://dl-cdn.alpinelinux.org/alpine/edge/main \
    --repository https://dl-cdn.alpinelinux.org/alpine/edge/community \
    --profile myos
```

Proses tamamlandıqdan sonra hazır `.iso` faylı `~/iso` qovluğunda yaranacaq.

## 🚀 İstifadə və Test Etmə

Yaradılmış ISO faylını virtual maşında (QEMU, VirtualBox, VMware) və ya birbaşa USB yaddaşa yazaraq (Rufus, Ventoy və ya `dd` ilə) köhnə və yeni kompüterlərdə test edə bilərsiniz:

**QEMU ilə sürətli test:**

```bash
qemu-system-x86_64 -m 1024 -cdrom ~/iso/alpine-myos-*.iso -boot d
```
*(Qeyd: Waterflow OS hətta 1 GB RAM ilə belə rahatlıqla işə düşür).*

## 🤖 GitHub Actions (CI/CD)

Layihədə `.github/workflows/build.yml` faylı vasitəsilə avtomatlaşdırılmış yığım prosesi qurulub. Repozitoriyaya yeni dəyişikliklər göndərildikdə (`push`) GitHub serverləri avtomatik olaraq Waterflow OS ISO faylını generasiya edir və **Artifacts** (və ya **Releases**) bölməsinə yükləyir.

## 🤝 Töhfə Vermək (Contributing)

Waterflow OS layihəsini inkişaf etdirmək üçün:

1. Repozitoriyanı **Fork** edin.
2. Yeni bir branch yaradın (`git checkout -b yeni-ozellik`).
3. Dəyişikliklərinizi edin və commit atın (`git commit -m 'Yeni özəllik əlavə edildi'`).
4. Branch-i push edin (`git push origin yeni-ozellik`).
5. **Pull Request** yaradın.

## 📄 Lisenziya

Bu layihə açıq mənbəlidir və təhsil, ofis və fərdi istifadə üçün sərbəst şəkildə paylana bilər.
