#!/bin/bash
set -euo pipefail

# 새 서버를 처음 준비할 때 서버의 프로젝트 루트에서 한 번 실행한다.
# 빌드와 앱 시작은 하지 않는다. 앱은 로컬에서 `npm run deploy`로 올린다.
#
# - 서버 빌드는 메모리가 작은 인스턴스에서 스왑을 오래 쓰므로 로컬 빌드 결과물을 쓴다
# - 다른 서버에서 같은 앱이 돌고 있으면 여기서 server 모드로 띄우는 순간
#   두 서버가 같은 주문을 함께 발송처리할 수 있어서, 앱 시작은 전환 시점으로 미룬다

echo "=== Smart Ship Automation 서버 준비 ==="

# 1. Node.js 확인 (로컬 빌드 결과물을 Node 20으로 실행한다)
echo "[1/5] Node.js 확인..."
if ! command -v node &> /dev/null; then
    echo "Node.js가 없습니다. 먼저 설치하세요:"
    echo "  curl -fsSL https://deb.nodesource.com/setup_20.x | sudo -E bash -"
    echo "  sudo apt-get install -y nodejs"
    exit 1
fi
node -v

# 2. 의존성 설치 — 서버 아키텍처용 네이티브 바이너리(better-sqlite3)를 여기서 받는다.
#    deploy-fast.sh가 이 바이너리를 standalone 폴더에 복사한다
echo "[2/5] npm ci..."
npm ci

# 3. Playwright chromium과 시스템 의존성
echo "[3/5] Playwright chromium 설치..."
npx playwright install --with-deps chromium

# 4. Caddy, PM2 (미설치 시)
echo "[4/5] Caddy·PM2 확인..."
if ! command -v caddy &> /dev/null; then
    sudo apt-get update -y
    sudo apt-get install -y debian-keyring debian-archive-keyring apt-transport-https curl
    curl -1sLf 'https://dl.cloudsmith.io/public/caddy/stable/gpg.key' \
        | sudo gpg --dearmor -o /usr/share/keyrings/caddy-stable-archive-keyring.gpg
    curl -1sLf 'https://dl.cloudsmith.io/public/caddy/stable/debian.deb.txt' \
        | sudo tee /etc/apt/sources.list.d/caddy-stable.list
    sudo apt-get update -y
    sudo apt-get install -y caddy
else
    echo "Caddy 이미 설치됨"
fi
if ! command -v pm2 &> /dev/null; then
    sudo npm install -g pm2
else
    echo "PM2 이미 설치됨"
fi

# 5. 필수 디렉토리
echo "[5/5] 디렉토리 생성..."
mkdir -p data logs

echo ""
echo "=== 서버 준비 완료 ==="
echo ""
echo "다음 단계:"
echo "  1. 서버에 .env.local을 두고 권한을 600으로 맞춘다 (DEPLOY_MODE=server)"
echo "  2. 이전하는 경우 옛 서버의 PM2를 멈춘 뒤 data/의 DB와 cookies.json을 옮긴다"
echo "  3. 로컬 .env.local의 DEPLOY_SSH_HOST를 이 서버로 바꾸고 로컬에서 npm run deploy"
echo "  4. 재부팅 뒤 자동 시작: pm2 startup이 출력하는 sudo 명령을 실행하고 pm2 save"
echo "  5. /etc/caddy/Caddyfile에 저장소 Caddyfile의 블록을 덧붙인다."
echo "     파일을 통째로 덮어쓰면 같은 서버의 다른 사이트 설정이 사라진다."
echo "     caddy validate --config /etc/caddy/Caddyfile 로 확인한 뒤 sudo systemctl reload caddy"
echo "  6. 방화벽에서 80·443을 연다 (iptables는 REJECT 규칙보다 앞 번호로 넣는다)"
echo "  7. 도메인 DNS A 레코드를 서버 공인 IP로 바꾼다"
echo "  8. 네이버 커머스 API센터의 허용 IP에 서버 공인 IP를 추가한다"
