# Gestão de resíduos hospitalares

Projeto A3 de Banco de Dados.

Hospitais geram muito resíduo perigoso e nem sempre conseguem acompanhar o caminho dele. Esse banco registra cada coleta, desde o setor de origem até o descarte final, com a empresa responsável e o número do MTR.

## O que tem no banco

- Tabelas de setores, funcionários, classes de resíduo, empresas, coletas e descartes
- Procedure `sp_registrar_descarte`, que registra o descarte e atualiza o status da coleta
- View `vw_rastreabilidade_residuos`, com o histórico de cada coleta
- View `vw_lotes_vencidos`, com o que ainda está no depósito e passou do prazo
- Índices, relatórios, usuários com permissões diferentes e dados de teste

## Como rodar

Feito para MySQL 8.

1. Abra o `script_gestao_hospitalar.sql` no MySQL Workbench com um usuário administrador
2. Execute o arquivo inteiro (`Ctrl+Shift+Enter`)

Atenção: o script apaga o banco `gestao_hospitalar`, se ele já existir, e cria de novo.

## Usuários

| Usuário | Acesso |
|---|---|
| `usr_enfermagem` | registra e consulta coletas, sem ver CPF |
| `usr_residuos` | registra descartes pela procedure e consulta empresas e views |
| `usr_gestao` | consulta as views |
| `usr_fiscalizacao` | consulta descartes, empresas e views |
| `usr_dba` | administra o banco |

As senhas que estão no script são só para teste.

## DER


![DER lógico](sql/der/DER_logico.png)