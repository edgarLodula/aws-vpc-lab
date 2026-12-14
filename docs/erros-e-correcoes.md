# Erros e correções

Cada erro foi uma lição sobre como a rede da AWS funciona. Para cada um, registro o que eu esperava, o que aconteceu, como percebi, o que corrigi e o que aprendi.

## 1. Route table pública na VPC errada

- **Esperava:** criar a `rt-public` na VPC do lab.
- **Aconteceu:** a route table foi criada na VPC de outro projeto.
- **Diagnóstico:** percebi ao editar as rotas. O nome da route table trazia o prefixo de outro projeto (`project_adopet-...`), que não tinha nada a ver com o lab. Ao conferir a coluna VPC, vi que o ID não era o da VPC do lab.
- **Correção:** criei uma nova route table na VPC `projeto-ed-lab`, com `0.0.0.0/0 -> IGW`, e associei as subnets públicas a ela. Depois renomeei os recursos do lab com o prefixo `projeto-ed-lab` para não confundir de novo.
- **Lição:** conferir sempre a VPC ao criar qualquer recurso; recursos de VPCs diferentes não se enxergam, e um prefixo de nome padronizado ajuda a perceber o erro.

## 2. NAT Gateway em subnet privada

- **Esperava:** o NAT funcionar a partir de qualquer subnet.
- **Aconteceu:** o NAT foi criado numa subnet privada, que não tem rota para o Internet Gateway, então não tinha como sair para a internet.
- **Diagnóstico:** conferi a route table da subnet onde o NAT estava e vi que ela não tinha a rota `0.0.0.0/0 -> IGW`. Essa rota é o que define uma subnet pública.
- **Correção:** recriei o NAT numa subnet pública, com um Elastic IP, e conferi que a `rt-private` apontava `0.0.0.0/0` para o novo NAT.
- **Lição:** o NAT precisa ficar numa subnet com rota para o IGW; é por ela que ele faz a ponte para as subnets privadas.

## 3. Subnets na mesma zona de disponibilidade

- **Esperava:** cada par de subnets em AZs diferentes.
- **Aconteceu:** as quatro subnets ficaram na mesma AZ (`us-east-1d`). O ALB exige subnets em pelo menos duas AZs, e as instâncias do ASG também ficariam concentradas.
- **Diagnóstico:** ao conferir a lista de subnets no console, a coluna Availability Zone mostrava `us-east-1d` para as quatro. Percebi isso antes de criar o ALB e o ASG, que dependem de subnets em duas AZs.
- **Correção:** recriei as subnets `b` numa AZ diferente (`us-east-1a`).
- **Lição:** alta disponibilidade começa na distribuição das subnets entre AZs; vale conferir a AZ de cada subnet logo na criação.

## 4. NACL sem as portas efêmeras

- **Esperava:** liberar a porta 80 bastaria para o tráfego funcionar.
- **Aconteceu:** a NACL é stateless. Sem as portas efêmeras (1024-65535) liberadas nos dois sentidos, as respostas seriam bloqueadas.
- **Diagnóstico:** ao revisar as regras que tinha montado, percebi que só havia regras para a ida do tráfego. Como a NACL não guarda estado, a volta precisa de regra própria. Para confirmar, removi as regras de saída das portas efêmeras para o ALB e vi os targets do `tg-app` ficarem `unhealthy`; ao restaurá-las, voltaram a `healthy`.
- **Correção:** adicionei as regras de resposta na entrada (120) e na saída (130 e 140).
- **Lição:** o Security Group guarda o estado da conexão, a NACL não; a volta do tráfego precisa de regra explícita.

## 5. Hipótese inicial errada sobre a disponibilidade

- **Aconteceu:** a página continuou respondendo, sem erro.
- **Hipótese inicial:** atribuí isso à reposição do ASG.
- **Causa real:** a redundância. Com duas instâncias `healthy` no `tg-app`, o ALB enviou todo o tráfego à que restou; o ASG só repôs a capacidade depois.
- **Lição:** o ALB dá a disponibilidade imediata; o ASG recupera a capacidade em seguida.
