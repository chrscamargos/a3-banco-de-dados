-- gestao_hospitalar: rastreabilidade de resíduos de serviços de saúde
-- mysql 8

drop database if exists gestao_hospitalar;
create database gestao_hospitalar character set utf8mb4;
use gestao_hospitalar;

-- 1. tabelas

create table setor_hospital (
    id_setor int auto_increment primary key,
    nome_setor varchar(255) not null,
    bloco_pavilhao varchar(50),
    responsavel_setor varchar(100)
);

create table classe_residuo (
    id_classe int auto_increment primary key,
    grupo_anvisa varchar(10) not null unique,
    descricao_classe varchar(500),
    nivel_periculosidade varchar(20) not null,
    tempo_max_armazenamento_horas int not null,
    constraint chk_grupo_anvisa check (grupo_anvisa in ('Grupo A', 'Grupo B', 'Grupo C', 'Grupo D', 'Grupo E')),
    constraint chk_periculosidade check (nivel_periculosidade in ('Baixo', 'Médio', 'Alto', 'Crítico')),
    constraint chk_tempo_max check (tempo_max_armazenamento_horas > 0)
);

create table empresa_destino (
    id_empresa int auto_increment primary key,
    razao_social varchar(150) not null,
    cnpj varchar(18) not null unique,
    licenca_ambiental varchar(100),
    tipo_tratamento varchar(100)
);

create table funcionario (
    id_funcionario int auto_increment primary key,
    id_setor int not null,
    nome varchar(100) not null,
    cpf varchar(14) not null unique,
    cargo varchar(50),
    constraint fk_funcionario_setor foreign key (id_setor) references setor_hospital (id_setor)
);

create table coleta_residuo (
    id_coleta int auto_increment primary key,
    id_setor int not null,
    id_classe int not null,
    id_funcionario int not null,
    peso_kg decimal(8,2) not null,
    data_hora_registro datetime not null,
    status_armazenamento varchar(30) not null default 'Em Depósito Temporário',
    constraint chk_peso_positivo check (peso_kg > 0),
    constraint chk_status check (status_armazenamento in ('Em Depósito Temporário', 'Processado')),
    constraint fk_coleta_setor foreign key (id_setor) references setor_hospital (id_setor),
    constraint fk_coleta_classe foreign key (id_classe) references classe_residuo (id_classe),
    constraint fk_coleta_funcionario foreign key (id_funcionario) references funcionario (id_funcionario)
);

create table descarte_final (
    id_descarte int auto_increment primary key,
    id_coleta int not null unique,
    id_empresa int not null,
    data_hora_descarte datetime not null,
    numero_certificado_mtr varchar(100) not null unique,
    custo_tratamento decimal(10,2),
    constraint chk_custo check (custo_tratamento is null or custo_tratamento >= 0),
    constraint fk_descarte_coleta foreign key (id_coleta) references coleta_residuo (id_coleta),
    constraint fk_descarte_empresa foreign key (id_empresa) references empresa_destino (id_empresa)
);

-- 2. índices

create index idx_coleta_status_data on coleta_residuo (status_armazenamento, data_hora_registro);
create index idx_descarte_data on descarte_final (data_hora_descarte);

-- 3. procedure

delimiter //

-- registra o descarte e atualiza o status da coleta
create procedure sp_registrar_descarte (
    in p_id_coleta int,
    in p_id_empresa int,
    in p_data_hora_descarte datetime,
    in p_numero_mtr varchar(100),
    in p_custo decimal(10,2)
)
begin
    declare v_status varchar(30);

    declare exit handler for sqlexception
    begin
        rollback;
        resignal;
    end;

    start transaction;

    select status_armazenamento into v_status
    from coleta_residuo
    where id_coleta = p_id_coleta
    for update;

    if v_status is null then
        signal sqlstate '45000' set message_text = 'coleta inexistente';
    end if;

    if v_status <> 'Em Depósito Temporário' then
        signal sqlstate '45000' set message_text = 'coleta já foi processada';
    end if;

    insert into descarte_final (id_coleta, id_empresa, data_hora_descarte, numero_certificado_mtr, custo_tratamento)
    values (p_id_coleta, p_id_empresa, p_data_hora_descarte, p_numero_mtr, p_custo);

    update coleta_residuo
    set status_armazenamento = 'Processado'
    where id_coleta = p_id_coleta;

    commit;
end //

delimiter ;

-- 4. dados de teste

insert into setor_hospital (nome_setor, bloco_pavilhao, responsavel_setor) values
('UTI Neonatal', 'Bloco A - 2º Andar', 'Dra. Maria Silva'),
('Centro Cirúrgico', 'Bloco B - 1º Andar', 'Dr. Carlos Eduardo'),
('Laboratório de Análises', 'Bloco A - Térreo', 'Dra. Ana Paula'),
('Pronto Atendimento', 'Bloco C - Térreo', 'Enf. Roberto Souza');

insert into classe_residuo (grupo_anvisa, descricao_classe, nivel_periculosidade, tempo_max_armazenamento_horas) values
('Grupo A', 'Resíduos Infectantes / Biológicos (sangue, tecidos, luvas contagiadas)', 'Alto', 24),
('Grupo B', 'Resíduos Químicos / Farmacêuticos (medicamentos vencidos, reagentes)', 'Médio', 48),
('Grupo C', 'Rejeitos Radioativos (exames de medicina nuclear)', 'Crítico', 12),
('Grupo D', 'Resíduos Comuns / Recicláveis (papelão, embalagens limpas)', 'Baixo', 72),
('Grupo E', 'Perfurocortantes (agulhas, ampolas de vidro, bisturis)', 'Alto', 24);

insert into empresa_destino (razao_social, cnpj, licenca_ambiental, tipo_tratamento) values
('EcoTrata Gestão Ambiental Ltda', '12.345.678/0001-90', 'LA-2024-0089', 'Autoclavagem e Incineração'),
('Recicla Hospitalar S.A.', '98.765.432/0001-10', 'LA-2023-0145', 'Reciclagem e Aterro Sanitário');

insert into funcionario (id_setor, nome, cpf, cargo) values
(1, 'João Pedro Santos', '111.222.333-44', 'Técnico de Enfermagem'),
(2, 'Fernanda Lima', '222.333.444-55', 'Auxiliar de Serviços Gerais'),
(3, 'Lucas Mendes', '333.444.555-66', 'Biomédico');

insert into coleta_residuo (id_setor, id_classe, id_funcionario, peso_kg, data_hora_registro) values
(2, 1, 2, 45.50, '2026-03-01 08:30:00'),
(2, 5, 2, 12.30, '2026-03-01 09:00:00'),
(1, 1, 1, 18.20, '2026-03-01 10:15:00'),
(3, 2, 3, 8.75, '2026-03-02 11:00:00'),
(4, 4, 2, 85.00, '2026-03-02 14:20:00');

-- a coleta 4 fica sem descarte
call sp_registrar_descarte(1, 1, '2026-03-01 16:00:00', 'MTR-2026-0001', 350.00);
call sp_registrar_descarte(2, 1, '2026-03-01 16:00:00', 'MTR-2026-0002', 180.00);
call sp_registrar_descarte(3, 1, '2026-03-01 17:30:00', 'MTR-2026-0003', 210.00);
call sp_registrar_descarte(5, 2, '2026-03-02 18:00:00', 'MTR-2026-0004', 120.00);

-- 5. views

-- rastreabilidade completa
create view vw_rastreabilidade_residuos as
select
    r.id_coleta,
    s.nome_setor,
    c.grupo_anvisa,
    f.nome as funcionario_responsavel,
    r.peso_kg,
    r.data_hora_registro,
    r.status_armazenamento,
    d.data_hora_descarte,
    d.numero_certificado_mtr,
    e.razao_social as empresa_destino,
    d.custo_tratamento
from coleta_residuo r
join setor_hospital s on r.id_setor = s.id_setor
join classe_residuo c on r.id_classe = c.id_classe
join funcionario f on r.id_funcionario = f.id_funcionario
left join descarte_final d on r.id_coleta = d.id_coleta
left join empresa_destino e on d.id_empresa = e.id_empresa;

-- lotes fora do prazo
create view vw_lotes_vencidos as
select
    r.id_coleta,
    s.nome_setor,
    c.grupo_anvisa,
    r.peso_kg,
    r.data_hora_registro,
    c.tempo_max_armazenamento_horas as prazo_horas,
    timestampdiff(hour, r.data_hora_registro, now()) as horas_em_deposito,
    timestampdiff(hour, r.data_hora_registro, now()) - c.tempo_max_armazenamento_horas as horas_excedidas
from coleta_residuo r
join setor_hospital s on r.id_setor = s.id_setor
join classe_residuo c on r.id_classe = c.id_classe
where r.status_armazenamento = 'Em Depósito Temporário'
  and now() > date_add(r.data_hora_registro, interval c.tempo_max_armazenamento_horas hour);

-- 6. relatórios

-- peso total por grupo anvisa
select
    c.grupo_anvisa,
    c.nivel_periculosidade,
    count(r.id_coleta) as total_coletas,
    coalesce(sum(r.peso_kg), 0) as total_peso_kg
from classe_residuo c
left join coleta_residuo r on c.id_classe = r.id_classe
group by c.id_classe, c.grupo_anvisa, c.nivel_periculosidade
order by total_peso_kg desc;

-- custo total por empresa destinatária
select
    e.razao_social,
    e.tipo_tratamento,
    count(d.id_descarte) as quantidade_descartes,
    sum(d.custo_tratamento) as custo_total_reais
from empresa_destino e
join descarte_final d on e.id_empresa = d.id_empresa
group by e.id_empresa, e.razao_social, e.tipo_tratamento;

-- descartes de março para fiscalização
select
    d.numero_certificado_mtr,
    d.data_hora_descarte,
    c.grupo_anvisa,
    r.peso_kg,
    s.nome_setor as setor_origem,
    e.razao_social,
    e.cnpj,
    e.licenca_ambiental,
    e.tipo_tratamento
from descarte_final d
join coleta_residuo r on d.id_coleta = r.id_coleta
join classe_residuo c on r.id_classe = c.id_classe
join setor_hospital s on r.id_setor = s.id_setor
join empresa_destino e on d.id_empresa = e.id_empresa
where d.data_hora_descarte >= '2026-03-01'
  and d.data_hora_descarte < '2026-04-01'
order by d.data_hora_descarte;

-- descartes dentro do prazo por grupo
select
    c.grupo_anvisa,
    count(*) as total_descartes,
    sum(d.data_hora_descarte <= date_add(r.data_hora_registro, interval c.tempo_max_armazenamento_horas hour)) as dentro_do_prazo
from descarte_final d
join coleta_residuo r on d.id_coleta = r.id_coleta
join classe_residuo c on r.id_classe = c.id_classe
group by c.id_classe, c.grupo_anvisa
order by c.grupo_anvisa;

select * from vw_rastreabilidade_residuos;
select * from vw_lotes_vencidos;

-- 7. usuários e permissões

-- senhas apenas para teste

-- enfermagem (sem acesso ao cpf)
create user if not exists 'usr_enfermagem'@'localhost' identified by 'trocar_senha_enfermagem';
grant select, insert (id_setor, id_classe, id_funcionario, peso_kg, data_hora_registro) on gestao_hospitalar.coleta_residuo to 'usr_enfermagem'@'localhost';
grant select on gestao_hospitalar.setor_hospital to 'usr_enfermagem'@'localhost';
grant select on gestao_hospitalar.classe_residuo to 'usr_enfermagem'@'localhost';
grant select (id_funcionario, nome) on gestao_hospitalar.funcionario to 'usr_enfermagem'@'localhost';

-- central de resíduos
create user if not exists 'usr_residuos'@'localhost' identified by 'trocar_senha_residuos';
grant execute on procedure gestao_hospitalar.sp_registrar_descarte to 'usr_residuos'@'localhost';
grant select on gestao_hospitalar.vw_rastreabilidade_residuos to 'usr_residuos'@'localhost';
grant select on gestao_hospitalar.vw_lotes_vencidos to 'usr_residuos'@'localhost';
grant select on gestao_hospitalar.empresa_destino to 'usr_residuos'@'localhost';

-- gestão
create user if not exists 'usr_gestao'@'localhost' identified by 'trocar_senha_gestao';
grant select on gestao_hospitalar.vw_rastreabilidade_residuos to 'usr_gestao'@'localhost';
grant select on gestao_hospitalar.vw_lotes_vencidos to 'usr_gestao'@'localhost';

-- fiscalização
create user if not exists 'usr_fiscalizacao'@'localhost' identified by 'trocar_senha_fiscal';
grant select on gestao_hospitalar.descarte_final to 'usr_fiscalizacao'@'localhost';
grant select on gestao_hospitalar.empresa_destino to 'usr_fiscalizacao'@'localhost';
grant select on gestao_hospitalar.vw_rastreabilidade_residuos to 'usr_fiscalizacao'@'localhost';
grant select on gestao_hospitalar.vw_lotes_vencidos to 'usr_fiscalizacao'@'localhost';

-- dba
create user if not exists 'usr_dba'@'localhost' identified by 'trocar_senha_dba';
grant all privileges on gestao_hospitalar.* to 'usr_dba'@'localhost' with grant option;
-- para o backup incluir a procedure
grant show_routine on *.* to 'usr_dba'@'localhost';

-- exemplo de revoke:
-- revoke insert on gestao_hospitalar.coleta_residuo from 'usr_enfermagem'@'localhost';

-- =====================================================
-- 8. backup e monitoramento
-- =====================================================
-- backup diário (terminal):
--   mysqldump -u usr_dba -p --single-transaction --no-tablespaces --routines gestao_hospitalar > backup.sql
-- restauração no terminal (criar o banco vazio antes, se não existir):
--   mysql -u root -p gestao_hospitalar < backup.sql
--
-- monitoramento (rodar no mysql):
--   show full processlist;
--   show engine innodb status;