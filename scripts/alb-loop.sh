#!/usr/bin/env bash
# Chama o ALB em loop e mostra a instancia e a AZ que responderam.
# Serve para gravar o GIF de evidencia (balanceamento) direto no terminal.
#
# Uso: ./scripts/alb-loop.sh <dns-do-alb> [quantidade] [intervalo-em-segundos]
#   ./scripts/alb-loop.sh projeto-ed-lab-alb-123456.us-east-1.elb.amazonaws.com 12 1
set -euo pipefail

alb="${1:?informe o DNS do ALB (output alb_dns_name do Terraform)}"
count="${2:-12}"
interval="${3:-1}"

for i in $(seq 1 "$count"); do
  html="$(curl -s --max-time 5 "http://${alb}/" || true)"
  inst="$(grep -o 'Instancia: [^<]*' <<<"$html" || echo 'sem resposta')"
  az="$(grep -o 'AZ: [^<]*' <<<"$html" || true)"
  printf '%2d  %s  %s\n' "$i" "$inst" "$az"
  sleep "$interval"
done
