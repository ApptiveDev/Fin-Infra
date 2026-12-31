#!/bin/bash
# VM이 켜질 때마다 실행된다. Docker가 이미 있으면 아무것도 하지 않는다.
# 앱 배포(Compose 파일, 이미지)는 Fin-BE의 Deploy 워크플로가 맡는다.
set -euo pipefail

if command -v docker >/dev/null 2>&1; then
  exit 0
fi

export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y docker.io docker-compose-v2 certbot systemd-zram-generator

# 메모리가 모자랄 때 디스크 대신 압축 메모리로 swap한다(dev와 같은 설정).
cat > /etc/systemd/zram-generator.conf <<'EOF'
[zram0]
zram-size = ram / 2
compression-algorithm = zstd
swap-priority = 100
EOF
systemctl daemon-reload
# 설치 직후 기본값으로 먼저 올라오므로 설정 파일을 만든 뒤 다시 띄운다.
systemctl restart systemd-zram-setup@zram0

systemctl enable --now docker
