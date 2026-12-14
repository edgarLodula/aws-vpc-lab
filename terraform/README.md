# Terraform: VPC + ALB + Auto Scaling Group

Mesmo ambiente que montei manualmente pelo console (ver o [README principal](../README.md)), agora como código. Sobe e derruba tudo com dois comandos.

## Pré-requisitos

- [Terraform](https://developer.hashicorp.com/terraform/install) >= 1.6
- Credenciais da AWS configuradas (`aws configure`, `aws sso login` ou variáveis `AWS_*`)
- Permissão para criar VPC, EC2, ELB, IAM e Auto Scaling na conta

## Subir

```bash
cd terraform
terraform init
terraform plan -out tfplan
terraform apply tfplan
```

Ao fim, o `apply` mostra os outputs. Abra o `alb_dns_name` no navegador e recarregue: o ID da instância e a AZ devem alternar. O primeiro acesso pode demorar 3 a 5 minutos, porque as instâncias instalam o Apache no boot.

Para validar a saída pelo NAT, abra uma sessão numa instância (**Systems Manager > Session Manager**) e rode `curl ifconfig.me`: o IP deve ser o do output `nat_public_ip`.

## Derrubar

```bash
terraform destroy
```

Isso remove tudo, inclusive o NAT Gateway e o Elastic IP, que são o que mais cobra. Confira no console, em **VPC > NAT gateways** e **VPC > Elastic IPs**, se não sobrou nada.

> Se você ainda tem o ambiente manual no ar, derrube-o antes. Os dois ambientes não colidem (todos os nomes levam o prefixo `project_name`), mas somam custo.

## Arquivos

| Arquivo | Conteúdo |
|---|---|
| `versions.tf` | Versões do Terraform e do provider, `default_tags` |
| `variables.tf` | Região, AZs, CIDRs, tamanho do ASG |
| `vpc.tf` | VPC, subnets, IGW, NAT, route tables, endpoint do S3 |
| `security.tf` | Security Groups encadeados e Network ACL |
| `compute.tf` | Role do SSM, Launch Template, Auto Scaling Group |
| `alb.tf` | ALB, Target Group, listener |
| `outputs.tf` | DNS do ALB, IP do NAT, IDs |
| `user_data.sh` | Instala o Apache e mostra instância e AZ |

## Decisões de projeto

- **Subnets públicas sem auto-assign de IP público.** Nada nelas precisa: o ALB recebe os próprios IPs e o NAT usa um Elastic IP.
- **AZs fixas por variável**, e não descobertas por data source, para o resultado não mudar se a AWS criar uma AZ nova na região.
- **Security Group `default` da VPC sem regras**, para que nada o use por engano.
- **Saída das instâncias limitada** a TCP 80 e 443; o ALB só fala com as instâncias na porta 80.
- **O ASG depende** da rota do NAT, das regras da NACL e do endpoint do S3, porque as instâncias instalam o Apache no primeiro boot e precisam de saída pronta.
- **A regra de DNS (UDP 53) da NACL manual foi omitida**: a [documentação da AWS](https://docs.aws.amazon.com/vpc/latest/userguide/vpc-network-acls.html) diz que NACLs não filtram o tráfego para o resolvedor da VPC.
- **IMDSv2 obrigatório**, disco criptografado e sem key pair.
- As regras da NACL ficam em recursos separados (`aws_network_acl_rule`) e o ASG só nasce depois delas: uma NACL nova nega tudo, e sem as regras as instâncias não teriam nem DNS nem saída.

## Exceções do Checkov

A varredura de segurança roda no CI. Estas checagens estão ignoradas de propósito, cada uma com o motivo ao lado do recurso (`# checkov:skip=...`):

| Checagem | Motivo |
|---|---|
| `CKV_AWS_2`, `CKV_AWS_103`, `CKV2_AWS_20`, `CKV_AWS_378` | Sem domínio nem certificado ACM, o lab usa só HTTP. Entra como próximo passo. |
| `CKV_AWS_150` | Proteção contra exclusão do ALB impediria o `terraform destroy`. |
| `CKV_AWS_91` | Access logs exigem um bucket S3 com policy. Próximo passo. |
| `CKV2_AWS_28` | WAF tem custo fixo mensal; fora do escopo. |
| `CKV2_AWS_11` | VPC Flow Logs geram custo de log. Próximo passo. |
| `CKV_AWS_260` | O ALB é público por desenho; a outra ocorrência é falso positivo (a origem é um SG, não `0.0.0.0/0`). |

## Estado e `.terraform.lock.hcl`

O estado fica local (`terraform.tfstate`), e o `.gitignore` o exclui porque ele pode conter dados da conta. Depois do primeiro `terraform init`, **commite o `.terraform.lock.hcl`**: ele fixa as versões do provider. Para uso em equipe, o próximo passo seria um backend remoto (S3 com bloqueio).

## O que foi e o que não foi verificado

O código passou na varredura do Checkov e foi lido como HCL sem erros de sintaxe. O `terraform fmt`, o `terraform validate` e o `apply` não foram executados no ambiente em que o código foi escrito (sem acesso ao registry do Terraform); o primeiro `terraform fmt` e `validate` rodam no CI. Se o `fmt -check` do CI reclamar, rode `terraform fmt -recursive` e faça o commit.
