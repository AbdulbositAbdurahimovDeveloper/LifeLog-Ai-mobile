#!/bin/bash
# LifeLog AI ni USB orqali ulangan iPhone'ga o'rnatadi yoki yangilaydi (imzoni ham 7 kunga uzaytiradi).
# Tartib: telefonni topish -> "meniki" degan tasdiq -> eng yangi .ipa -> o'rnatish.
# --pause: tugagach oynani ochiq qoldiradi (tugma birikmasi va ikonka uchun).
set -uo pipefail
PATH="$PATH:$HOME/.local/bin"
TOOL=$(cd "$(dirname "$(readlink -f "$0")")" && pwd)
REPO=$(dirname "$TOOL")
CACHE=${LIFELOG_CACHE:-$HOME/.local/share/lifelog-iphone}
WAIT=${LIFELOG_WAIT:-180}   # telefonni kutish, soniya
POLL=${LIFELOG_POLL:-15}    # yig'ishni tekshirish oralig'i, soniya
CODE=(lib ios assets pubspec.yaml pubspec.lock .github/workflows/ios.yml)

[ "${1:-}" = --pause ] && trap 'exec 9>&-; echo; read -rp "Oynani yopish uchun Enter bosing... " _' EXIT
step() { printf '\n\033[1m%s\033[0m\n' "$*"; }
die() { printf '\n\033[31mTo'\''xtadi:\033[0m %s\n' "$*"; exit 1; }
retry() { local i; for i in 1 2 3 4; do "$@" && return 0; sleep 2; done; return 1; }
g() { (cd "$REPO" && timeout 25 gh "$@" 2>/dev/null); }

mkdir -p "$CACHE"
exec 9>"$CACHE/lock"; flock -n 9 || die "Skript boshqa oynada ishlayapti. O'sha oynani toping yoki yoping, keyin qayta bosing."

# --- 1. Telefon ---------------------------------------------------------
phones() { timeout 5 idevice_id -l 2>/dev/null | awk 'NF && !s[$1]++ {print $1}'; }
info() { timeout 8 ideviceinfo -s -u "$1" -k "$2" 2>/dev/null | head -1; }
label() {
  local model; model=$(info "$1" ProductType)
  case $model in iPhone15,3) model="iPhone 14 Pro Max" ;; '') model="model noma'lum" ;; esac
  echo "$(info "$1" DeviceName), $model, iOS $(info "$1" ProductVersion) (ID ...${1: -4})"
}

step "1/4 Telefon qidirilyapti"
hint=""; end=$((SECONDS + WAIT))
while mapfile -t list < <(phones); [ ${#list[@]} -eq 0 ]; do
  [ $SECONDS -lt $end ] || die "iPhone topilmadi. Kabelni tekshirib, qayta ishga tushiring."
  if lsusb | grep -q 'ID 05ac:12'; then
    now="Kabel ulangan, lekin telefon javob bermayapti: qulfini oching. 10 soniyada topilmasa, kabelni sug'urib qayta ulang."
  else now="iPhone ulanmagan. Kabel bilan ulang va qulfini oching, kutyapman..."; fi
  [ "$now" = "$hint" ] || echo "$now"; hint=$now; sleep 2
done

UDID=${list[0]}
if [ ${#list[@]} -gt 1 ]; then
  echo "Bir nechta telefon ulangan:"
  for i in "${!list[@]}"; do echo "  $((i + 1))) $(label "${list[i]}")"; done
  read -rp "Raqamini yozing: " n || die "Telefon tanlanmadi."
  [[ $n =~ ^[1-9]$ ]] && [ "$n" -le ${#list[@]} ] || die "Bunday raqam yo'q."
  UDID=${list[n - 1]}
fi
echo "Topildi: $(label "$UDID")"
read -rp "Bu sizning telefoningizmi? (ha/yo'q): " yes || yes=""
case ${yes,,} in ha | h | xa | y | yes | meniki | "ha meniki") ;; *) die "Tasdiqlanmadi, telefonga hech narsa o'rnatilmadi." ;; esac

paired() { timeout 8 idevicepair -u "$UDID" "$1" >/dev/null 2>&1; }
if ! paired validate; then
  echo "Telefonda \"Trust\" ni bosib, telefon parolini kiriting..."
  end=$((SECONDS + WAIT))
  until paired pair && paired validate; do
    [ $SECONDS -lt $end ] || die "Telefon bu kompyuterga ruxsat bermadi (Trust)."; sleep 2
  done
fi

# --- 2. Eng yangi versiya -----------------------------------------------
step "2/4 Eng yangi versiya tekshirilyapti"
retry timeout 30 git -C "$REPO" fetch -q origin main || die "GitHub'ga ulanib bo'lmadi. Internet va VPN'ni tekshiring."
NEW=$(git -C "$REPO" rev-parse FETCH_HEAD)
VER=$(git -C "$REPO" show "$NEW:pubspec.yaml" | sed -n 's/^version: *//p')
echo "GitHub'dagi versiya: $VER"
git -C "$REPO" diff --quiet "$NEW" -- "${CODE[@]}" ||
  echo "Diqqat: kompyuterdagi kod GitHub'dagidan farq qiladi. Telefonga GitHub'dagisi o'rnatiladi."

# Ilova kodi o'zgarmagan commit uchun qayta yig'ilmaydi
same() { git -C "$REPO" diff --quiet "$1" "$NEW" -- "${CODE[@]}" 2>/dev/null; }
runs() { g run list --workflow ios.yml --branch main --limit 10 --json databaseId,headSha,status,conclusion --jq '.[]|"\(.databaseId) \(.headSha) \(.status) \(.conclusion)"'; }
good() { unzip -tqq "$1" >/dev/null 2>&1 && unzip -l "$1" | grep -q 'Payload/Runner.app/Info.plist'; }
download() { # run_id sha
  local d; d=$(mktemp -d "$CACHE/tmp.XXXXXX")
  if (cd "$REPO" && timeout 180 gh run download "$1" -n ipa -D "$d") 2>/dev/null && good "$d"/*.ipa; then
    rm -f "$CACHE"/*.ipa; mv "$d"/*.ipa "$CACHE/$2.ipa"; rm -rf "$d"; IPA=$CACHE/$2.ipa; return 0
  fi
  rm -rf "$d"; return 1
}
wait_build() { # run_id sha
  local s t0=$SECONDS
  while :; do
    s=$(g run view "$1" --json status,conclusion --jq '"\(.status) \(.conclusion)"')
    case $s in completed\ success) echo; break ;; completed*) echo; die "GitHub'da yig'ish xato bilan tugadi: gh run view $1 --log-failed" ;; esac
    [ $((SECONDS - t0)) -lt 2400 ] || die "Yig'ish 40 daqiqadan oshdi. Keyinroq qayta ishga tushiring."
    printf '\r  yig'\''ilyapti: %d:%02d ' $(((SECONDS - t0) / 60)) $(((SECONDS - t0) % 60)); sleep "$POLL"
  done
  retry download "$1" "$2" || die "Tayyor .ipa yuklab olinmadi. Qayta ishga tushiring, u qaytadan yig'ilmaydi."
}

IPA=""
for f in "$CACHE"/*.ipa; do
  [ -e "$f" ] && same "$(basename "$f" .ipa)" && good "$f" && IPA=$f && echo "Shu versiya kompyuterda tayyor turibdi." && break
done
if [ -z "$IPA" ]; then
  all=$(retry runs) || die "GitHub yig'ishlar ro'yxatini bermadi. Internet va VPN'ni tekshiring."
  while read -r id sha status result; do
    [ -n "$id" ] && same "$sha" || continue
    if [ "$status" != completed ]; then echo "Yangi versiya allaqachon yig'ilyapti."; wait_build "$id" "$sha"; break; fi
    if [ "$result" = success ]; then echo "Tayyor versiya yuklab olinyapti..."; retry download "$id" "$sha" && break; fi
  done <<<"$all"
fi
if [ -z "$IPA" ]; then
  echo "Yangi versiya GitHub'da yig'iladi, odatda 4-5 daqiqa. Telefon ulangan tursin."
  out=$(g workflow run ios.yml --ref main) || die "Yig'ish boshlanmadi. Qayta ishga tushiring."
  id=$(grep -oE '[0-9]+$' <<<"$out" | tail -1)
  [ -n "$id" ] || die "Yig'ish boshlandi, lekin raqami olinmadi. Bir daqiqadan keyin qayta ishga tushiring."
  wait_build "$id" "$NEW"
fi

# --- 3. Apple ID --------------------------------------------------------
step "3/4 Apple ID tekshirilyapti"
apple() { /usr/bin/python3 "$TOOL/apple-direct.py" "$@"; }
if xtool auth status 2>/dev/null | grep -q '^Logged in'; then echo "Kirilgan."; else
  echo "Apple ID'ga kirish kerak. Parol va kodni shu yerga o'zingiz yozasiz."
  apple xtool auth login --mode password || die "Apple ID'ga kirilmadi. Ketma-ket urinmang, README'dagi \"Muammo chiqsa\" bo'limini ko'ring."
fi

# --- 4. O'rnatish -------------------------------------------------------
step "4/4 LifeLog AI $VER o'rnatilyapti"
phones | grep -qx "$UDID" || die "Telefon uzilib qoldi. Qayta ulab, skriptni yana ishga tushiring."
apple xtool install --usb --udid "$UDID" "$IPA" || die "O'rnatilmadi. Telefon qulfi ochiq va internet borligini tekshirib, qayta urinib ko'ring."
printf '\n\033[32mTayyor!\033[0m LifeLog AI %s telefonda. Imzo taxminan %s gacha ishlaydi.\n' "$VER" "$(date -d '+7 days' '+%d.%m.%Y %H:%M')"
echo "Ochilmasa: Settings > Privacy & Security > Developer Mode, va Settings > General > VPN & Device Management > Trust."
