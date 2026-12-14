# Evidências

Prints e GIF que provam que o ambiente funcionou. Salve em `docs/img/` com estes nomes e depois descomente as linhas de imagem no README.

## Antes de capturar: remova dados da conta

- **Account ID** (12 dígitos): aparece no canto superior direito do console, em ARNs e em URLs. Cubra com um retângulo sólido; **desfoque (blur) não basta**, porque pode ser revertido.
- IDs de recursos (`vpc-...`, `i-...`, `nat-...`, `eipalloc-...`) e o IP do Elastic IP: pode deixar o prefixo e cobrir o resto, ou cobrir tudo.
- Feche o menu do usuário e a barra com o e-mail da conta.
- Dica: no console, em **Configurações da conta**, dá para ocultar o Account ID na barra; ainda assim, confira o print inteiro antes de publicar.

## Checklist de prints

| Arquivo | O que mostrar | O que prova |
|---|---|---|
| `01-vpc-subnets.png` | VPC > Subnets, com as 4 subnets, CIDRs e AZs | Endereçamento e 2 AZs |
| `02-rt-public.png` | Route table pública, aba Routes (`0.0.0.0/0 -> igw`) e Subnet associations | Subnet pública = rota para o IGW |
| `03-rt-private.png` | Route table privada, com a rota do NAT e a do endpoint (`pl-...`) | Saída pelo NAT e tráfego do S3 privado |
| `04-sg-chain.png` | `app-sg`, regra de entrada com origem `sg-...` do ALB | Encadeamento de Security Groups, sem SSH |
| `05-nacl.png` | NACL das subnets privadas, entrada e saída | Stateless e portas efêmeras |
| `06-targets-healthy.png` | Target Group, aba Targets, 2 `healthy` em AZs diferentes | Health checks e 2 AZs |
| `07-asg.png` | Auto Scaling Group, Instance management, 2 `InService` | Elasticidade e HA |
| `08-session-manager.png` | Sessão aberta numa instância, com `curl ifconfig.me` | Acesso sem SSH e saída pelo NAT |
| `09-nat-eip.png` | Elastic IPs, mostrando o IP do NAT (cobrir parte do número) | O IP do `ifconfig.me` é o do NAT |
| `10-terminate.png` | Instância em `Terminating` e outra `Pending` | Reposição pelo ASG |

## GIF do ALB alternando instância e AZ

Duas opções, ambas curtas (10 a 15 segundos):

1. **Navegador:** abra o DNS do ALB e grave a tela recarregando a página (F5) algumas vezes, de modo que se vejam o ID da instância e a AZ mudando. Ferramentas: [ScreenToGif](https://www.screentogif.com/) (Windows) ou [Kap](https://getkap.co/) (macOS).
2. **Terminal:** rode `./scripts/alb-loop.sh <dns-do-alb> 12 1` e grave o terminal. Saída esperada: linhas alternando entre as duas instâncias e as duas AZs.

Salve como `docs/img/alb-balanceamento.gif`. Mantenha abaixo de ~5 MB, com 800 px de largura ou menos (no ScreenToGif, reduza a taxa de quadros para 8 a 10 fps).

## Como incluir no README

```markdown
![ALB alternando instância e AZ](docs/img/alb-balanceamento.gif)
![Targets healthy nas duas AZs](docs/img/06-targets-healthy.png)
```
