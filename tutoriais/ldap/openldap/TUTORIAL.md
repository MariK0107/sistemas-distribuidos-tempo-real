# Tutorial: OpenLDAP com Replicação Provider–Consumer

**Disciplina:** Sistemas Distribuídos e de Tempo Real  
**Tecnologia:** OpenLDAP  
**Arquitetura:** Provider–Consumer  
**Imagem utilizada:** `vegardit/openldap:2.6.10`  
**Data dos testes:** 02/12/2026

---

## 1. Visão geral

### 1.1 O que é o OpenLDAP?

O OpenLDAP é uma implementação de código aberto do protocolo LDAP (Lightweight Directory Access Protocol), utilizado para consultar e gerenciar informações organizadas em diretórios.

Ele permite centralizar informações como usuários, grupos e contas de serviço, facilitando a autenticação e a consulta de dados por diferentes aplicações e sistemas.

Neste tutorial, será apresentada uma implementação distribuída do OpenLDAP utilizando Docker Compose, com dois servidores que trabalham em conjunto por meio de replicação:

- **Provider:** servidor principal, responsável por receber alterações no diretório.
- **Consumer:** servidor secundário, responsável por receber e disponibilizar os dados replicados para consultas.

### 1.2 Objetivo do laboratório

O objetivo é demonstrar a configuração de dois servidores OpenLDAP em uma arquitetura Provider–Consumer, utilizando comunicação segura por TLS e replicação de dados.

Serão realizados testes para verificar:

- A sincronização inicial entre os servidores.
- A replicação de novas entradas.
- A disponibilidade de consultas no Consumer durante a indisponibilidade do Provider.
- A recuperação do Provider após uma interrupção.

### 1.3 Arquitetura utilizada

A arquitetura é composta por dois containers independentes, conectados por uma rede Docker dedicada.

```mermaid
flowchart TB
    A[Aplicações e clientes LDAP]
    P[Provider - OpenLDAP 2.6.10]
    C[Consumer - OpenLDAP 2.6.10]

    A -->|Escritas e consultas| P
    A -->|Consultas de leitura| C
    P -->|Syncrepl sobre LDAPS/TLS| C
```

O Provider recebe as alterações realizadas no diretório e as transmite ao Consumer por meio do mecanismo de replicação Syncrepl.

O Consumer mantém uma cópia dos dados e permite consultas de leitura.

A replicação é assíncrona. Portanto, pode existir um pequeno intervalo entre uma alteração no Provider e sua disponibilidade no Consumer.

Durante uma falha do Provider, o Consumer continua respondendo às consultas com os últimos dados recebidos. Entretanto, ele não assume automaticamente a função de escrita do Provider.

### 1.4 Vantagens e limitações

**Vantagens:**

- Centralização das informações de diretório.
- Replicação dos dados entre servidores.
- Continuidade das consultas de leitura durante a indisponibilidade do Provider.
- Separação entre operações de escrita e leitura.
- Facilidade de implantação e reprodução utilizando Docker Compose.

**Limitações:**

- A replicação é assíncrona, podendo haver atraso na atualização dos dados.
- O Consumer não realiza gravações nessa arquitetura.
- Não existe promoção automática do Consumer para Provider.
- A configuração exige cuidados com certificados, permissões e credenciais.

### 1.5 Alternativas e quando não utilizar

Entre as alternativas ao OpenLDAP estão o Microsoft Active Directory e o 389 Directory Server.

O OpenLDAP pode não ser a melhor escolha quando o ambiente depende de integração nativa com ferramentas específicas do Active Directory, quando não há equipe para administrar um serviço LDAP ou quando a aplicação precisa de um banco de dados transacional em vez de um diretório hierárquico.

---

## 2. Conceitos fundamentais

Para compreender a implementação, é importante conhecer os seguintes conceitos:

| Conceito | Descrição |
|---|---|
| LDAP | Protocolo utilizado para acessar e gerenciar informações organizadas em diretórios. |
| Diretório | Estrutura hierárquica que armazena entradas e informações, como usuários, grupos e organizações. |
| DN (Distinguished Name) | Nome que identifica uma entrada dentro do diretório, indicando sua posição na hierarquia. |
| LDIF | Formato de texto utilizado para representar, importar e modificar entradas LDAP. |
| Provider | Servidor que recebe alterações e disponibiliza os dados para replicação. |
| Consumer | Servidor que recebe os dados replicados e disponibiliza consultas de leitura. |
| Syncrepl | Mecanismo de replicação do OpenLDAP que mantém os dados do Consumer sincronizados com o Provider. |
| TLS/LDAPS | Tecnologias utilizadas para proteger a comunicação LDAP por meio de criptografia. |

---

## 3. Pré-requisitos

### 3.1 Sistema operacional

O laboratório foi desenvolvido em um computador com:

- Windows 64 bits.
- Docker Desktop para Windows.
- WSL 2 habilitado.
- Visual Studio Code com terminal PowerShell.

### 3.2 Versões utilizadas

| Componente | Versão |
|---|---|
| Docker Engine | 29.10.1 |
| Docker Compose | 5.8.1 |
| OpenLDAP | 2.6.10 |
| Alpine Linux (geração dos certificados) | 3.22 |

As versões são as utilizadas durante a implementação e os testes realizados em 02/12/2026.

### 3.3 Recursos de hardware

Para o laboratório, foi utilizado um computador com:

- Processador com 8 CPUs lógicas.
- Aproximadamente 8 GB de memória RAM.
- Limite de aproximadamente 2 GB de memória para o Docker.
- 1 GB de swap configurado para o Docker.

Recomenda-se reservar espaço em disco suficiente para as imagens Docker, os volumes de dados e os certificados.

### 3.4 Portas utilizadas

| Servidor | Serviço | Porta no computador | Porta no container |
|---|---|---:|---:|
| Provider | LDAP | 1389 | 389 |
| Provider | LDAPS | 1636 | 636 |
| Consumer | LDAP | 2389 | 389 |
| Consumer | LDAPS | 2636 | 636 |

A comunicação de replicação entre os servidores utiliza LDAPS, na porta 636 dentro da rede Docker.

As portas LDAPS disponibilizadas no computador são 1636 para o Provider e 2636 para o Consumer.

### 3.5 Ferramentas necessárias

- Docker Desktop.
- Docker Compose.
- Visual Studio Code ou outro editor de texto.
- PowerShell.
- Conexão com a internet para baixar as imagens necessárias.

---

## 4. Instalação

### 4.1 Instalação do Docker Desktop

Primeiramente, é necessário instalar o Docker Desktop para Windows, utilizando a versão compatível com a arquitetura do computador.

Durante a instalação, deve-se habilitar o uso do WSL 2.

Após a instalação, abrir o Docker Desktop e aguardar a inicialização do Docker Engine.

Para verificar se a instalação foi realizada corretamente, executar no PowerShell:

```powershell
docker --version
docker compose version
```

Também é possível testar o funcionamento do Docker com:

```powershell
docker run --rm hello-world
```

A execução bem-sucedida confirma que o Docker está operacional.

### 4.2 Organização dos arquivos

Dentro do repositório da disciplina, foi criada a seguinte estrutura:

```text
tutoriais/
└── ldap/
    └── openldap/
        ├── .env                  (arquivo local, não versionado)
        ├── .env.example
        ├── docker-compose.yml
        ├── TUTORIAL.md
        ├── PRATICA.md
        ├── TEORIA.md
        ├── usuario-teste.ldif
        ├── certs/
        │   └── .gitignore
        └── scripts/
            └── gerar-certificados.sh
```

Os arquivos `PRATICA.md` e `TEORIA.md` são mantidos como materiais complementares.

Os certificados, as chaves privadas e a senha de replicação são gerados ou criados localmente dentro da pasta `certs/`. Esses arquivos não são publicados no repositório.

### 4.3 Configuração das variáveis de ambiente

O arquivo `.env.example` contém os parâmetros necessários para a inicialização dos servidores:

```ini
# Imagem e versão do OpenLDAP
LDAP_IMAGE=vegardit/openldap:2.6.10

# Identificação do diretório
LDAP_INIT_ORG_DN=DC=sdtr,DC=uniube,DC=br
LDAP_INIT_ORG_NAME=Laboratorio SDTR Uniube

# Administrador do diretório
LDAP_INIT_ROOT_USER_DN=uid=admin,DC=sdtr,DC=uniube,DC=br
LDAP_INIT_ROOT_USER_PW=senha-laboratorio-123

# Portas de acesso no computador
LDAP_PROVIDER_PORT=1389
LDAP_CONSUMER_PORT=2389
```

Para criar o arquivo local de configuração, copiar o modelo a partir da raiz do repositório:

```powershell
Copy-Item .\tutoriais\ldap\openldap\.env.example .\tutoriais\ldap\openldap\.env
```

Em seguida, editar o arquivo `.env` e substituir a senha de exemplo por uma senha própria para o laboratório.

O arquivo `.env` não deve ser enviado ao repositório público, pois contém informações privadas. O `.env.example` deve permanecer com uma senha fictícia, apenas como modelo.

### 4.4 Geração dos certificados

A comunicação segura entre os servidores utiliza certificados TLS.

Como o ambiente Windows utilizado não possuía o OpenSSL instalado, foi utilizado um container temporário Alpine Linux para executar o script de geração dos certificados.

O arquivo `scripts/gerar-certificados.sh` contém:

```sh
#!/bin/sh
set -eu

cd /certs

echo "Gerando autoridade certificadora..."

openssl req -x509 -newkey rsa:4096 -nodes \
  -keyout ca.key \
  -out ca.crt \
  -days 3650 \
  -subj "/CN=SDTR OpenLDAP Lab CA"

for NODE in provider consumer; do
  echo "Gerando certificado para $NODE..."

  openssl req -new -newkey rsa:2048 -nodes \
    -keyout "$NODE.key" \
    -out "$NODE.csr" \
    -subj "/CN=$NODE" \
    -addext "subjectAltName=DNS:$NODE"

  openssl x509 -req \
    -in "$NODE.csr" \
    -CA ca.crt \
    -CAkey ca.key \
    -CAcreateserial \
    -out "$NODE.crt" \
    -days 365 \
    -sha256 \
    -copy_extensions copy

  rm "$NODE.csr"
done

rm -f ca.key ca.srl

echo "Certificados gerados com sucesso!"
```

Para executar o script a partir da raiz do repositório:

```powershell
docker run --rm -v "${PWD}/tutoriais/ldap/openldap/certs:/certs" -v "${PWD}/tutoriais/ldap/openldap/scripts/gerar-certificados.sh:/gerar-certificados.sh:ro" alpine:3.22 sh -c "apk add --no-cache openssl && sh /gerar-certificados.sh"
```

O script gera:

- `ca.crt`: certificado da autoridade certificadora.
- `provider.crt`: certificado do Provider.
- `provider.key`: chave privada do Provider.
- `consumer.crt`: certificado do Consumer.
- `consumer.key`: chave privada do Consumer.

A chave privada da autoridade certificadora é removida ao final da geração.

Os certificados e as chaves privadas devem permanecer protegidos e não devem ser publicados no repositório.

**Criação da senha de replicação**

Antes de iniciar os containers, crie o arquivo `certs/replication-password` dentro da pasta `openldap/certs`.

Abra a pasta `certs` no Visual Studio Code, crie um novo arquivo com o nome `replication-password` e insira nele uma senha forte, escolhida localmente.

Essa mesma senha será utilizada pelo Provider e pelo Consumer para autenticar a replicação.

O arquivo contém uma credencial privada e não deve ser enviado ao GitHub. A pasta `certs/` possui um `.gitignore` que protege esse arquivo, os certificados e as chaves geradas.

### 4.5 Download da imagem

A imagem utilizada é `vegardit/openldap:2.6.10`.

O download pode ser realizado com:

```powershell
docker pull vegardit/openldap:2.6.10
```

---

## 5. Configuração

### 5.1 Arquivo Docker Compose

O arquivo `docker-compose.yml` define os dois servidores, suas configurações, volumes e rede:

```yaml
services:
  provider:
    image: ${LDAP_IMAGE}
    container_name: openldap-provider
    hostname: provider
    restart: unless-stopped

    environment:
      LDAP_INIT_ORG_DN: ${LDAP_INIT_ORG_DN}
      LDAP_INIT_ORG_NAME: ${LDAP_INIT_ORG_NAME}
      LDAP_INIT_ROOT_USER_DN: ${LDAP_INIT_ROOT_USER_DN}
      LDAP_INIT_ROOT_USER_PW: ${LDAP_INIT_ROOT_USER_PW}
      LDAP_INIT_REPLICATION_ROLE: provider
      LDAP_TLS_VERIFY_CLIENT: "never"

    ports:
      - "${LDAP_PROVIDER_PORT}:389"
      - "1636:636"

    volumes:
      - provider-config:/etc/ldap/slapd.d
      - provider-data:/var/lib/ldap
      - ./certs/provider.crt:/run/secrets/ldap/server.crt:ro
      - ./certs/provider.key:/run/secrets/ldap/server.key:ro
      - ./certs/replication-password:/run/secrets/ldap-replication-password:ro

    networks:
      - ldap-network

  consumer:
    image: ${LDAP_IMAGE}
    container_name: openldap-consumer
    hostname: consumer
    restart: unless-stopped

    environment:
      LDAP_INIT_ORG_DN: ${LDAP_INIT_ORG_DN}
      LDAP_INIT_ORG_NAME: ${LDAP_INIT_ORG_NAME}
      LDAP_INIT_ROOT_USER_DN: ${LDAP_INIT_ROOT_USER_DN}
      LDAP_INIT_ROOT_USER_PW: ${LDAP_INIT_ROOT_USER_PW}
      LDAP_INIT_REPLICATION_ROLE: consumer
      LDAP_INIT_REPLICATION_PROVIDER_URI: ldaps://provider

    ports:
      - "${LDAP_CONSUMER_PORT}:389"
      - "2636:636"

    volumes:
      - consumer-config:/etc/ldap/slapd.d
      - consumer-data:/var/lib/ldap
      - ./certs/consumer.crt:/run/secrets/ldap/server.crt:ro
      - ./certs/consumer.key:/run/secrets/ldap/server.key:ro
      - ./certs/ca.crt:/run/secrets/ldap/ca.crt:ro
      - ./certs/replication-password:/run/secrets/ldap-replication-password:ro

    depends_on:
      - provider

    networks:
      - ldap-network

networks:
  ldap-network:
    driver: bridge

volumes:
  provider-config:
  provider-data:
  consumer-config:
  consumer-data:
```

### 5.2 Explicação das configurações

**Imagem:** os dois servidores utilizam a mesma imagem e versão do OpenLDAP, garantindo compatibilidade entre os nós.

**Provider:** recebe as alterações no diretório e disponibiliza os dados para replicação.

**Consumer:** utiliza o endereço `ldaps://provider` para localizar o servidor principal pela rede Docker.

**Syncrepl:** é o mecanismo responsável pela sincronização dos dados entre Provider e Consumer.

**TLS:** os certificados são montados nos containers para proteger a comunicação. O Consumer utiliza o certificado da autoridade certificadora para validar o certificado do Provider durante a replicação.

**Volumes nomeados:** cada servidor possui volumes próprios para armazenar sua configuração e seus dados. Isso permite preservar as informações mesmo após a recriação dos containers.

**Rede Docker:** a rede `ldap-network` permite a comunicação entre os servidores utilizando seus nomes de serviço.

**depends_on:** define a ordem de inicialização dos containers, iniciando o Provider antes do Consumer. Isso não garante, por si só, que o serviço LDAP já esteja pronto para receber conexões.

### 5.3 Inicialização dos servidores

A partir da raiz do repositório, executar:

```powershell
docker compose --env-file .\tutoriais\ldap\openldap\.env -f .\tutoriais\ldap\openldap\docker-compose.yml config --quiet
```

Esse comando verifica a configuração do Docker Compose.

Depois, iniciar os serviços:

```powershell
docker compose --env-file .\tutoriais\ldap\openldap\.env -f .\tutoriais\ldap\openldap\docker-compose.yml up -d
```

Para verificar os containers:

```powershell
docker compose --env-file .\tutoriais\ldap\openldap\.env -f .\tutoriais\ldap\openldap\docker-compose.yml ps
```

Os dois serviços devem aparecer com o status `Up`.

---

## 6. Demonstração prática

### 6.1 Verificação dos logs

Para consultar os logs do Provider:

```powershell
docker logs openldap-provider
```

Para consultar os logs do Consumer:

```powershell
docker logs openldap-consumer
```

Durante a inicialização, foi possível observar o carregamento do mecanismo de replicação e o estabelecimento da comunicação TLS entre os servidores.

Nos logs do Consumer, a mensagem `Initial syncrepl refresh completed` indica que a sincronização inicial foi concluída.

### 6.2 Consulta ao Provider

Para consultar as entradas armazenadas no Provider:

```powershell
docker exec -e LDAPTLS_REQCERT=never -it openldap-provider ldapsearch -x -H ldaps://localhost:636 -D "uid=admin,dc=sdtr,dc=uniube,dc=br" -W -b "dc=sdtr,dc=uniube,dc=br" "(objectClass=*)"
```

O parâmetro `-W` solicita a senha do administrador.

A consulta utiliza LDAPS para proteger a comunicação.

### 6.3 Consulta ao Consumer

Para consultar as entradas replicadas no Consumer:

```powershell
docker exec -e LDAPTLS_REQCERT=never -it openldap-consumer ldapsearch -x -H ldaps://localhost:636 -D "uid=admin,dc=sdtr,dc=uniube,dc=br" -W -b "dc=sdtr,dc=uniube,dc=br" "(objectClass=*)"
```

Após a sincronização inicial, os dois servidores retornaram 17 entradas, com resultado:

```text
result: 0 Success
numEntries: 17
```

Isso confirmou que os dados existentes no Provider foram replicados para o Consumer.

### 6.4 Teste de replicação de uma nova entrada

Para verificar se novas alterações também são replicadas, será criado o arquivo `usuario-teste.ldif` na pasta `openldap`.

A partir da raiz do repositório, executar no PowerShell:

```powershell
@'
dn: uid=teste-replicacao,ou=External,ou=Users,dc=sdtr,dc=uniube,dc=br
objectClass: top
objectClass: inetOrgPerson
uid: teste-replicacao
cn: Teste Replicacao
sn: Replicacao
givenName: Teste
mail: teste-replicacao@example.com
'@ | Set-Content -Encoding ascii .\tutoriais\ldap\openldap\usuario-teste.ldif
```

O comando cria o arquivo com os dados da nova entrada.

O arquivo será copiado para o container Provider:

```powershell
docker cp .\tutoriais\ldap\openldap\usuario-teste.ldif openldap-provider:/tmp/usuario-teste.ldif
```

Em seguida, a entrada será adicionada ao diretório:

```powershell
docker exec -e LDAPTLS_REQCERT=never -it openldap-provider ldapadd -x -H ldaps://localhost:636 -D "uid=admin,dc=sdtr,dc=uniube,dc=br" -W -f /tmp/usuario-teste.ldif
```

A saída esperada é semelhante a:

```text
adding new entry "uid=teste-replicacao,ou=External,ou=Users,dc=sdtr,dc=uniube,dc=br"
```

Depois, será realizada uma consulta no Consumer:

```powershell
docker exec -e LDAPTLS_REQCERT=never -it openldap-consumer ldapsearch -x -H ldaps://localhost:636 -D "uid=admin,dc=sdtr,dc=uniube,dc=br" -W -b "dc=sdtr,dc=uniube,dc=br" "(uid=teste-replicacao)"
```

O Consumer deverá retornar a entrada criada no Provider:

```text
dn: uid=teste-replicacao,ou=External,ou=Users,dc=sdtr,dc=uniube,dc=br
uid: teste-replicacao
cn: Teste Replicacao
sn: Replicacao
givenName: Teste
mail: teste-replicacao@example.com

result: 0 Success
numEntries: 1
```

Esse teste confirma a replicação de uma nova entrada entre os servidores.

---

## 7. Verificação e testes de falha

### 7.1 Simulação de falha do Provider

Para simular a indisponibilidade do servidor principal, foi executado:

```powershell
docker stop openldap-provider
```

O comando interrompe o container Provider, mantendo o Consumer em funcionamento.

### 7.2 Consulta durante a indisponibilidade

Com o Provider desligado, foi realizada uma consulta diretamente no Consumer:

```powershell
docker exec -e LDAPTLS_REQCERT=never -it openldap-consumer ldapsearch -x -H ldaps://localhost:636 -D "uid=admin,dc=sdtr,dc=uniube,dc=br" -W -b "dc=sdtr,dc=uniube,dc=br" "(objectClass=*)"
```

O Consumer respondeu normalmente, retornando os 17 registros já replicados naquele momento:

```text
result: 0 Success
numEntries: 17
```

Esse resultado demonstra que o Consumer continua atendendo consultas de leitura mesmo quando o Provider está indisponível.

É importante destacar que esse comportamento não representa failover automático. O Consumer não assume a função de escrita do Provider. Ele disponibiliza os últimos dados recebidos pela replicação.

### 7.3 Recuperação do Provider

Após o teste, o Provider foi iniciado novamente:

```powershell
docker start openldap-provider
```

Para verificar o estado dos dois servidores:

```powershell
docker compose --env-file .\tutoriais\ldap\openldap\.env -f .\tutoriais\ldap\openldap\docker-compose.yml ps
```

Os dois containers retornaram ao estado `Up`.

### 7.4 Resultados dos testes

| Teste | Resultado observado |
|---|---|
| Inicialização dos servidores | Sucesso |
| Comunicação segura via LDAPS | Sucesso |
| Sincronização inicial | 17 entradas encontradas nos dois servidores |
| Consulta ao Consumer com Provider desligado | Sucesso |
| Recuperação do Provider | Sucesso |
| Adição de nova entrada no Provider | Sucesso |
| Consulta da nova entrada no Consumer | Sucesso |

Os testes demonstraram a replicação de dados e a continuidade das consultas de leitura durante a indisponibilidade do servidor principal.

---

## 8. Problemas comuns

### 8.1 Docker não reconhecido no PowerShell

**Problema:** o terminal apresenta a mensagem de que `docker` não é reconhecido como comando.

**Possíveis soluções:**

- Verificar se o Docker Desktop está instalado.
- Abrir o Docker Desktop e aguardar sua inicialização.
- Reiniciar o terminal ou o computador após a instalação.
- Conferir se o WSL 2 está habilitado.

### 8.2 Erro de confidencialidade LDAP

**Mensagem:**

```text
ldap_bind: Confidentiality required (13)
```

**Causa:** o servidor exige uma conexão protegida para autenticação.

**Solução:** utilizar LDAPS em vez de realizar a autenticação por uma conexão LDAP sem criptografia.

### 8.3 Erro ao validar o certificado

**Mensagem:**

```text
ldap_sasl_bind(SIMPLE): Can't contact LDAP server (-1)
```

**Possível causa:** o cliente LDAP não confia na autoridade certificadora utilizada pelo laboratório.

Nos testes locais foi utilizado:

```powershell
-e LDAPTLS_REQCERT=never
```

Essa opção desativa a verificação do certificado pelo cliente. A comunicação continua utilizando TLS, mas a identidade do servidor não é validada pelo cliente.

Essa configuração foi utilizada somente para facilitar os testes locais com certificados próprios. Em ambientes reais, deve-se configurar a validação correta da autoridade certificadora, em vez de desativar essa verificação.

### 8.4 Comando LDAP não recebe a senha

Quando o comando utiliza `-W`, o cliente LDAP solicita a senha no terminal.

Para garantir que a solicitação interativa funcione, utilizar `docker exec -it`, mantendo o terminal interativo.

### 8.5 Alterações nas variáveis de ambiente não são aplicadas

As variáveis `LDAP_INIT_` da imagem são utilizadas durante a inicialização de uma nova configuração do diretório.

Como os dados são preservados em volumes nomeados, alterar o `.env` depois da inicialização não significa que o diretório existente será automaticamente recriado.

É necessário compreender o impacto da alteração antes de remover volumes, pois eles armazenam os dados dos servidores.

---

## 9. Limpeza do ambiente

Para interromper os containers sem apagar os dados persistidos, executar:

```powershell
docker compose --env-file .\tutoriais\ldap\openldap\.env -f .\tutoriais\ldap\openldap\docker-compose.yml down
```

Esse comando remove os containers e a rede criada pelo Compose, mas mantém os volumes nomeados.

Caso seja necessário remover também os volumes e apagar os dados do laboratório, utilizar:

```powershell
docker compose --env-file .\tutoriais\ldap\openldap\.env -f .\tutoriais\ldap\openldap\docker-compose.yml down -v
```

**Atenção:** o uso de `-v` apaga os dados armazenados nos volumes nomeados. Essa operação deve ser realizada somente quando não houver necessidade de preservar o diretório.

Os arquivos locais de configuração, certificados e scripts não são removidos por esses comandos.

---

## 10. Referências

- **OpenLDAP Project.** Documentação oficial do OpenLDAP. Disponível em: https://www.openldap.org/doc/admin26/
- **VegarIT.** Docker OpenLDAP — documentação da imagem e das variáveis de configuração. Disponível em: https://github.com/vegardit/docker-openldap
- **Docker.** Docker Compose — documentação oficial. Disponível em: https://docs.docker.com/compose/
- **Docker.** Docker Desktop para Windows. Disponível em: https://docs.docker.com/desktop/setup/install/windows-install/
- **Docker Hub.** Imagem `vegardit/openldap:2.6.10`. Disponível em: https://hub.docker.com/r/vegardit/openldap

**Data de realização e verificação do laboratório:** 02/12/2026.