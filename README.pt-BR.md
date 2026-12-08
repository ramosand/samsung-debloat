# Samsung Smart TV (Tizen) — Kit de Debloat e Otimização

> **[Read in English](README.md)**

Kit prático em **3 camadas** para agilizar Samsung Smart TVs com **Tizen OS**, desativando rastreamento/ACR, bloqueando anúncios na tela inicial via DNS e desinstalando serviços nativos pesados via **SDB (Smart Development Bridge)** — **sem precisar instalar Java nem o Tizen Studio inteiro**.

Testado na **Samsung The Frame 32" (`QN32LS03B`, Tizen 6.5)** e na **Samsung Q80T 55" (`QN55Q80TAGXZD`, Tizen 5.5)**; compatível com a maioria das Samsung Smart TVs Tizen (2020–2026).

---

## Por que 3 camadas?

Diferente de Android TV / Google TV, TVs Samsung rodam **Tizen OS**:
1. **Serviços nativos `.tpk`** (como Samsung TV Plus, Gaming Hub, Alexa, motores de escuta de voz, AdPlayer, anúncios direcionados e Samsung Health Daemon) **podem ser desinstalados de verdade via SDB**.
2. **Apps pré-instalados da Samsung App Store** (`.wgt`) são bloqueados via SDB (`wascmd`), devendo ser removidos ou ocultados pelo menu **Apps → Engrenagem** na própria TV.
3. **Banners, prévias e telemetria ACR** vêm pela rede e são eliminados com mais eficiência na **camada de DNS**.

---

## Camada 1: Ajustes nativos na TV (5 min, sem risco)

1. **Desativar rastreamento (ACR) e anúncios personalizados:**
   - **Configurações → Todas as Configurações → Geral e Privacidade → Termos e Privacidade → Opções de Privacidade**.
   - Desmarque **Serviços de Informações de Visualização (ACR)**, **Publicidade Baseada em Interesses** e **Serviços de Reconhecimento de Voz** (se não usar).
2. **Desativar inicialização automática pesada:**
   - **Configurações → Geral e Privacidade → Opções da Tela Inicial**.
   - Desative **Iniciar com Smart Hub Home** e **Executar último aplicativo automaticamente**.
3. **Limpar cache e memória:**
   - **Configurações → Suporte → Cuidados com o Dispositivo → Iniciar**.
   - Faça um **Cold Reboot** (segure o botão Power por ~5s até o logo Samsung aparecer, ou tire da tomada por 15s).

---

## Camada 2: Bloqueio de anúncios e telemetria via DNS

### Opção A: NextDNS (recomendado — gratuito e sem hardware extra)
1. Crie uma conta gratuita em [nextdns.io](https://nextdns.io).
2. Em **Privacidade → Listas de bloqueio**, ative **HaGeZi - Native Tracker - Samsung** (ou ative **Samsung** em *Proteção contra rastreamento nativo*).
3. Opcionalmente use [`dns/samsung-blocklist.txt`](dns/samsung-blocklist.txt) e mantenha [`dns/samsung-whitelist.txt`](dns/samsung-whitelist.txt) como referência caso algum app/login precise de liberação.
4. Na TV: **Configurações → Conexão → Rede → Status da Rede → Configurações de IP → DNS Manual**, coloque o IPv4 do NextDNS e faça um **Cold Reboot**.

### Opção B: AdGuard DNS público (teste rápido, sem conta)
Configure o DNS manual da TV para **`94.140.14.14`** e faça um Cold Reboot.

### Opção C: Pi-hole / AdGuard Home
Assine a lista oficial do HaGeZi para Samsung:
```text
https://cdn.jsdelivr.net/gh/hagezi/dns-blocklists@latest/adblock/native.samsung.txt
```

---

## Camada 3: Remoção de serviços nativos via SDB (macOS e Linux)

### 1. Instalar o `sdb` standalone (sem Java nem Tizen Studio)
```bash
git clone https://github.com/ramosand/samsung-debloat.git
cd samsung-debloat
./scripts/tizen-debloat.sh install-sdb
```
> **Macs Apple Silicon (M1/M2/M3/M4):** o binário oficial do `sdb` é `x86_64`. O instalador detecta automaticamente se o **Rosetta 2** está instalado e oferece a instalação caso necessário.

### 2. Ativar o Modo Desenvolvedor na TV
1. Descubra o IP local do seu computador (você pode rodar `./scripts/tizen-debloat.sh local-ip`, ex: `192.168.15.15`).
2. Na TV, abra a tela **Apps**.
3. Digite **`1 2 3 4 5`** no controle remoto (em controles minimalistas, aperte `123` para abrir o teclado numérico).
4. Ative **Developer Mode** para **ON**.
5. Em **Host PC IP**, digite o IP do seu computador e confirme (**OK**).
6. **Tire a TV da tomada por 15 segundos (Cold Reboot)** e ligue novamente. *(Na linha The Frame, apertar Power só ativa o Modo Arte/standby e NÃO abre a porta `26101`.)*
7. Veja o IP da TV em **Configurações → Conexão → Rede → Status da Rede**.

### 3. Diagnosticar, conectar e limpar
```bash
# 1. Verificar Modo Desenvolvedor e porta 26101
./scripts/tizen-debloat.sh info <IP_DA_TV>

# 2. Conectar na TV
./scripts/tizen-debloat.sh connect <IP_DA_TV>

# 3. Salvar backup completo da lista de apps (em logs/)
./scripts/tizen-debloat.sh list

# 4. Simular a remoção do preset seguro (dry run)
./scripts/tizen-debloat.sh remove-file presets/safe-debloat.txt --dry-run

# 5. Remover os serviços do preset seguro (com confirmação; use -y para pular o prompt)
./scripts/tizen-debloat.sh remove-file presets/safe-debloat.txt

# 5b. Exemplo: manter o Samsung TV Plus sem editar o preset
./scripts/tizen-debloat.sh remove-file presets/safe-debloat.txt --exclude com.samsung.tv.tvplus,com.samsung.tv.tvPlusDeeplinker

# 6. Desconectar e encerrar o servidor local do SDB
./scripts/tizen-debloat.sh disconnect
```

### Finalização recomendada
1. Faça um **Cold Reboot** na TV (tire da tomada por 10s) para liberar a RAM dos serviços removidos.
2. **Desative o Modo Desenvolvedor** (`Apps → 1 2 3 4 5 → OFF`) para fechar a porta `26101` por segurança. Os pacotes continuam removidos.
3. Caso algum dia queira restaurar tudo, uma **Restauração de Fábrica** na TV traz todos os pacotes originais de volta.

---

## Licença
[MIT](LICENSE)
