# AWS VPC Lab: aplicação web em EC2 com foco em rede

[![terraform-ci](https://github.com/<seu-usuario>/<seu-repositorio>/actions/workflows/terraform-ci.yml/badge.svg)](https://github.com/<seu-usuario>/<seu-repositorio>/actions/workflows/terraform-ci.yml)

Laboratório de estudo em que montei uma VPC própria com uma aplicação web em alta disponibilidade. Primeiro construí tudo à mão, pelo console da AWS, para entender a rede por baixo (endereçamento, roteamento, camadas de segurança e o caminho do tráfego). Depois reescrevi o ambiente em **Terraform**, com `apply` e `destroy`, e adicionei CI com verificação de formatação, validação e varredura de segurança.

**Região:** `us-east-1` (N. Virgínia)

## Como usar o repositório

| Quero... | Vá para |
|---|---|
| Subir e derrubar o ambiente | [terraform/README.md](terraform/README.md) |
| Entender o raciocínio e os erros | Este README e [docs/erros-e-correcoes.md](docs/erros-e-correcoes.md) |
| Ver provas de que funcionou | [docs/evidencias.md](docs/evidencias.md) |

## Arquitetura

![Arquitetura: VPC com subnets públicas e privadas em 2 AZs, ALB, NAT, ASG e endpoint do S3](docs/architecture.svg)

O diagrama editável (com a biblioteca de ícones da AWS do draw.io) está em [docs/architecture.drawio](docs/architecture.drawio).

Fluxo de entrada: usuário -> ALB (subnets públicas) -> instância pelo IP privado (subnets privadas). As instâncias não têm IP público e não têm SSH aberto; o acesso é pelo Session Manager.

## Serviços utilizados

VPC, subnets, Internet Gateway, NAT Gateway, route tables, Security Groups, Network ACL, IAM (role e instance profile), Launch Template, Application Load Balancer, Target Group, Auto Scaling Group, Systems Manager Session Manager e VPC Gateway Endpoint para S3.

## Plano de endereçamento

| Recurso | CIDR | AZ |
|---|---|---|
| VPC | `10.0.0.0/16` | n/a |
| public-a | `10.0.1.0/24` | [CONFIRMAR NO CONSOLE: criada em us-east-1d] |
| public-b | `10.0.2.0/24` | [CONFIRMAR NO CONSOLE: AZ escolhida na recriação] |
| private-a | `10.0.11.0/24` | [CONFIRMAR NO CONSOLE: criada em us-east-1d] |
| private-b | `10.0.12.0/24` | [CONFIRMAR NO CONSOLE: AZ escolhida na recriação] |

Decisões: `/16` na VPC é o maior bloco que a AWS aceita e deixa espaço para crescer; `/24` por subnet dá 251 IPs utilizáveis (a AWS reserva 5); a numeração separa públicas (1x) de privadas (11x) e deixa faixas livres para subnets futuras.

## Cronologia

| # | Etapa | O que foi feito | Conceito |
|---|---|---|---|
| 1 | VPC e endereçamento | VPC `10.0.0.0/16` e 4 subnets `/24` em 2 AZs | CIDR, subnets, IPs reservados |
| 2 | Internet Gateway e rota pública | IGW anexado; `rt-public` com `0.0.0.0/0 -> IGW`, associada às subnets públicas | Subnet pública = rota para o IGW |
| 3 | Route table privada | `rt-private` associada às subnets privadas | Main table vs. tabela explícita |
| 4 | NAT Gateway | NAT público numa subnet pública com Elastic IP; rota `0.0.0.0/0 -> NAT` na `rt-private` | Saída iniciada de dentro, tradução de IP, custo por hora |
| 5 | Security Groups | `alb-sg` (HTTP 80 da internet) e `app-sg` (HTTP 80 só do `alb-sg`) | Stateful, referência de SG por SG |
| 6 | IAM role e Launch Template | `ec2-ssm-role` (`AmazonSSMManagedInstanceCore`) e `lt-app` (AL2023, t3.micro, user data com Apache, IMDSv2) | Menor privilégio, acesso sem SSH |
| 7 | Target Group e ALB | `tg-app` e `alb-app` internet-facing em 2 subnets públicas, listener 80 | Balanceamento, health checks |
| 8 | Auto Scaling Group | `app-asg` nas 2 subnets privadas, mínimo 2, ligado ao `tg-app` | Elasticidade, alta disponibilidade |
| 9 | Testes de rede | Session Manager, `ifconfig.me` mostrando o IP do NAT, encerrar instância e ver o ASG repor | Caminho do pacote, redundância |
| 10 | NACL | `nacl-private` (regras abaixo) | Stateless, portas efêmeras |
| 11 | Gateway Endpoint S3 | Endpoint associado à `rt-private`; rota via prefix list | Tráfego privado, economia de NAT |

## Segurança em camadas

- **Security Groups (stateful):** `alb-sg` aceita HTTP 80 da internet; `app-sg` aceita HTTP 80 somente do `alb-sg`. Nenhuma porta 22 aberta.
- **IMDSv2 obrigatório** no Launch Template: o token exigido dificulta o roubo de credenciais da role por SSRF.
- **Sem IP público nas instâncias:** a entrada é sempre pelo ALB; a saída, pelo NAT.
- **Network ACL (stateless)** nas subnets privadas:

| Sentido | Nº | Protocolo / porta | Origem ou destino | Ação |
|---|---|---|---|---|
| Entrada | 100 | TCP 80 | `10.0.1.0/24` | Allow |
| Entrada | 110 | TCP 80 | `10.0.2.0/24` | Allow |
| Entrada | 120 | TCP 1024-65535 | `0.0.0.0/0` | Allow |
| Saída | 100 | TCP 443 | `0.0.0.0/0` | Allow |
| Saída | 110 | TCP 80 | `0.0.0.0/0` | Allow |
| Saída | 120 | UDP 53 | `10.0.0.2/32` | Allow (desnecessária, ver nota) |
| Saída | 130 | TCP 1024-65535 | `10.0.1.0/24` | Allow |
| Saída | 140 | TCP 1024-65535 | `10.0.2.0/24` | Allow |

**Nota sobre a regra 120 (DNS):** a documentação da AWS informa que as NACLs não filtram o tráfego para o resolvedor DNS da VPC (o endereço VPC+2, aqui `10.0.0.2`). Ela não faz mal, mas não é necessária, e por isso não existe na versão em Terraform.

As regras 130 e 140 de saída foram removidas de propósito num teste para observar o `tg-app` ficar `unhealthy` e, depois, restauradas. [CONFIRMAR: mantenha esta frase só se você viu isso acontecer; acrescente o status observado e o tempo.]

## User data

```bash
#!/bin/bash
dnf install -y httpd
systemctl enable --now httpd
TOKEN=$(curl -s -X PUT "http://169.254.169.254/latest/api/token" -H "X-aws-ec2-metadata-token-ttl-seconds: 60")
AZ=$(curl -s -H "X-aws-ec2-metadata-token: $TOKEN" http://169.254.169.254/latest/meta-data/placement/availability-zone)
ID=$(curl -s -H "X-aws-ec2-metadata-token: $TOKEN" http://169.254.169.254/latest/meta-data/instance-id)
echo "<h1>Lab ed</h1><p>Instancia: $ID</p><p>AZ: $AZ</p>" > /var/www/html/index.html
```

A página mostra o ID da instância e a AZ, o que permite ver o balanceamento ao recarregar o DNS do ALB. A instalação do Apache também serve de teste do NAT.

## Testes realizados

- Recarregar o DNS do ALB e ver instância e AZ alternarem.
- Abrir sessão nas instâncias pelo Session Manager, sem SSH.
- `curl ifconfig.me` de dentro de uma instância privada devolveu o IP do NAT, não o da instância.
- Encerrar uma instância: o ALB manteve a página no ar e o ASG repôs a capacidade.
- Remover as regras de saída de portas efêmeras da NACL: targets ficaram `unhealthy`; ao restaurar, voltaram a `healthy`.

## Erros e correções

Ver detalhes em [docs/erros-e-correcoes.md](docs/erros-e-correcoes.md). Resumo:

1. Route table pública criada na VPC de outro projeto.
2. NAT Gateway criado numa subnet privada.
3. As quatro subnets ficaram na mesma AZ.
4. NACL sem as portas efêmeras, por esquecer que é stateless.
5. Hipótese inicial errada sobre por que a página não caiu ao encerrar uma instância.

## Custos e limpeza

Estimativa por hora, em `us-east-1`, sob demanda, com tráfego baixo e sem contar o free tier nem transferência de dados:

| Item | Cálculo | US$/hora |
|---|---|---|
| NAT Gateway | 1 × 0,045 | 0,0450 |
| ALB (hora) | 1 × 0,0225 | 0,0225 |
| ALB (capacidade) | ~1 LCU × 0,008 | 0,0080 |
| IPv4 público | 3 × 0,005 (1 do NAT + 1 do ALB em cada AZ) | 0,0150 |
| EC2 `t3.micro` | 2 × 0,0104 (valor de referência) | 0,0208 |
| EBS gp3 | 2 × 8 GB | ~0,0020 |
| **Total** | | **~0,113** |

| Período ligado | Custo aproximado |
|---|---|
| Uma sessão de 4 horas | ~US$ 0,45 |
| Um dia (24 h) | ~US$ 2,70 |
| Um mês inteiro (730 h) | ~US$ 83 |

Fontes dos preços: [Amazon VPC](https://aws.amazon.com/vpc/pricing/) (NAT e IPv4 público) e [Elastic Load Balancing](https://aws.amazon.com/elasticloadbalancing/pricing/) (ALB). Confira os valores atuais na [AWS Pricing Calculator](https://calculator.aws/), porque os preços mudam. O NAT e o ALB respondem por mais da metade do custo e o endpoint do S3 não cobra nada; ele ainda evita o US$ 0,045 por GB que o NAT cobraria no tráfego para o S3.

### Ordem de destruição

Com Terraform, basta `terraform destroy` dentro de `terraform/`. No ambiente manual, siga esta ordem para evitar erros de dependência:

1. `app-asg`: desired e minimum em 0, depois deletar.
2. `alb-app` e `tg-app`.
3. NAT Gateway (esperar `Deleted`).
4. Liberar o Elastic IP.
5. Route tables, IGW, subnets, Security Groups e, por último, a VPC.

O Gateway Endpoint S3 e a NACL não geram custo. Depois de qualquer destruição, confira em **VPC > NAT gateways**, **VPC > Elastic IPs** e **EC2 > Load Balancers** que nada ficou para trás.

## O que aprendi

Entrei no projeto esperando algo bem mais simples. Achei que montar uma VPC com subnets fosse criar uns recursos e pronto, e descobri o quanto de conceito precisa estar certo para a rede funcionar.

Rede e endereçamento. Aprendi a ler CIDR e a planejar a faixa da VPC e das subnets, sabendo que a AWS reserva 5 endereços em cada subnet. Entendi que uma subnet só é pública por causa da rota para o Internet Gateway, e não por uma configuração dela. Também aprendi que o NAT Gateway precisa ficar numa subnet pública e que ele deixa as instâncias privadas saírem para a internet sem aceitar conexões vindas de fora.

Duas camadas de segurança, com lógicas diferentes. Os Security Groups guardam o estado da conexão, e referenciar um SG por outro mantém as regras corretas mesmo quando os IPs mudam. A NACL não guarda estado, então a volta do tráfego precisa de regra própria nas portas efêmeras (1024-65535). Errei isso na primeira tentativa e vi na prática o Target Group ficar unhealthy quando removi essas regras.

Acesso e permissões. Usei o Session Manager no lugar do SSH, com uma role de menor privilégio, e deixei o IMDSv2 obrigatório para dificultar o roubo de credenciais por SSRF.

Alta disponibilidade e elasticidade. Montei o ALB, o Target Group e o Auto Scaling Group em duas zonas de disponibilidade. Quando terminei uma instância, a página continuou no ar, e a minha primeira explicação estava errada: quem manteve o serviço foi a redundância (havia outra instância saudável), e o ASG só repôs a capacidade depois.

Custo. Vi que NAT Gateway, ALB e IPv4 público cobram por hora mesmo sem uso, e que o Gateway Endpoint do S3 não cobra e evita o custo de dados do NAT. Passei a destruir tudo ao fim de cada sessão, na ordem certa, e a conferir se sobrou algum Elastic IP.

Erros que me ensinaram mais. Criei a route table na VPC errada, coloquei o NAT numa subnet privada e deixei as subnets na mesma zona de disponibilidade. Cada erro mostrou uma regra de como a rede da AWS funciona, e aprendi a diagnosticar conferindo VPC, AZ, rotas e associações antes de procurar um problema mais complexo.

Infraestrutura como código. Depois de montar tudo à mão, reescrevi o ambiente em Terraform, com apply e destroy, e adicionei um CI que verifica formatação, validade e segurança do código. Isso me mostrou a diferença entre entender o console e conseguir reproduzir o ambiente de forma repetível e revisável.

## Limitações e trade-offs

- **Só HTTP (porta 80):** sem HTTPS no ALB. Em produção, usaria certificado do ACM e redirecionamento 80 -> 443.
- **Um único NAT Gateway:** é um ponto único de falha para a saída das subnets privadas. Um NAT por AZ resolve, ao custo de mais horas cobradas.
- **NACL, regra de entrada 120:** aceita TCP 1024-65535 de qualquer origem porque, sendo stateless, não dá para saber de onde virão as respostas. Quem protege as instâncias é o `app-sg`; a NACL é defesa adicional.
- **Regra UDP 53 da NACL:** desnecessária, porque a NACL não filtra DNS do resolvedor da VPC (ver a nota na seção de segurança). Mantida no ambiente manual; omitida no Terraform.

## Infraestrutura como código

O mesmo ambiente está em [terraform/](terraform/): VPC, subnets, IGW, NAT, route tables, Security Groups encadeados, NACL, role do SSM, Launch Template, ALB, Target Group, ASG e Gateway Endpoint do S3. Subir e derrubar:

```bash
cd terraform
terraform init
terraform apply
terraform destroy
```

Detalhes, decisões de projeto e a lista de exceções de segurança estão no [terraform/README.md](terraform/README.md).

## Integração contínua

O workflow [`terraform-ci.yml`](.github/workflows/terraform-ci.yml) roda a cada push e pull request:

- `terraform fmt -check`: formatação.
- `terraform validate`: sintaxe e consistência (sem credenciais da AWS).
- **Checkov**: varredura de segurança do código. As exceções são poucas e cada uma tem o motivo registrado ao lado do recurso.

## Evidências

Prints do console e um GIF do ALB alternando instância e AZ ficam em `docs/img/`. O roteiro de captura, com o cuidado de ocultar o Account ID, está em [docs/evidencias.md](docs/evidencias.md).

<!-- Depois de adicionar as imagens, descomente:
![ALB alternando instância e AZ](docs/img/alb-balanceamento.gif)
![Targets healthy nas duas AZs](docs/img/06-targets-healthy.png)
-->

## Estrutura do repositório

```
.
├── README.md
├── .github/workflows/terraform-ci.yml
├── terraform/             # código do ambiente (apply / destroy)
├── scripts/alb-loop.sh    # chama o ALB em loop, para gravar o GIF
└── docs/
    ├── architecture.svg   # diagrama (imagem)
    ├── architecture.drawio# diagrama editável
    ├── erros-e-correcoes.md
    ├── evidencias.md
    └── img/               # prints e GIF
```

## Próximos passos

- HTTPS no ALB com certificado do ACM e redirecionamento 80 para 443.
- Um NAT Gateway por AZ, para alta disponibilidade também na saída.
- Access logs do ALB e VPC Flow Logs.
- Backend remoto do Terraform (S3 com bloqueio de estado).
