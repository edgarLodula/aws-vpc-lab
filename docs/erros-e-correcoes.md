# Erros e correções

Cada erro foi uma lição sobre como a rede da AWS funciona. Os trechos marcados com `[preencher]` são o diagnóstico em suas próprias palavras: complete antes de publicar.

## 1. Route table pública na VPC errada

- **Esperava:** criar a `rt-public` na VPC do lab.
- **Aconteceu:** a route table foi criada na VPC de outro projeto.
- **Diagnóstico:** [preencher: como percebeu, ex.: coluna VPC na lista de route tables]
- **Correção:** criei uma nova route table na VPC do lab, com `0.0.0.0/0 -> IGW`, e associei as subnets públicas a ela.
- **Lição:** conferir sempre a VPC ao criar qualquer recurso; recursos de VPCs diferentes não se enxergam.

## 2. NAT Gateway em subnet privada

- **Esperava:** o NAT funcionar a partir de qualquer subnet.
- **Aconteceu:** o NAT foi criado numa subnet privada, que não tem rota para o Internet Gateway, então não saía para a internet.
- **Diagnóstico:** [preencher]
- **Correção:** recriei o NAT numa subnet pública, com Elastic IP.
- **Lição:** o NAT precisa ficar numa subnet com rota para o IGW; ele faz a ponte para as subnets privadas.

## 3. Subnets na mesma zona de disponibilidade

- **Esperava:** cada par de subnets em AZs diferentes.
- **Aconteceu:** as quatro subnets ficaram na mesma AZ (`us-east-1d`). O ALB exige subnets em pelo menos duas AZs, e as instâncias do ASG também ficariam concentradas.
- **Diagnóstico:** [preencher: ex.: coluna Availability Zone das subnets ou das instâncias]
- **Correção:** recriei as subnets `b` numa AZ diferente.
- **Lição:** alta disponibilidade começa na distribuição das subnets entre AZs.

## 4. NACL sem as portas efêmeras

- **Esperava:** liberar a porta 80 bastaria para o tráfego funcionar.
- **Aconteceu:** a NACL é stateless; sem as portas efêmeras (1024-65535) liberadas nos dois sentidos, as respostas eram bloqueadas.
- **Diagnóstico:** [preencher]
- **Correção:** adicionei as regras de resposta na entrada e na saída.
- **Lição:** Security Group guarda o estado da conexão, NACL não; a volta precisa de regra explícita.

## 5. Hipótese inicial errada sobre a disponibilidade

- **Aconteceu:** a página continuou respondendo sem erro.
- **Hipótese inicial:** atribuí isso à reposição do ASG.
- **Causa real:** a redundância. Com duas instâncias `healthy` no `tg-app`, o ALB enviou todo o tráfego à que restou; o ASG só repôs a capacidade depois.
- **Lição:** o ALB dá a disponibilidade imediata; o ASG recupera a capacidade em seguida.
