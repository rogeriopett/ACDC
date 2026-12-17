//Atualizacoes:
//2026.12.16 - Criado: relatorios de matriculas do Firenet (MatriculasRel, rel01 a rel27 da rota firenet/matriculas do Phill; o
//             Contrato, rel19, nao foi portado). Os filtros que o relatorio escolhido nao usa ficam desabilitados.
import { useContext, useEffect, useState } from 'react';

import { PettButton } from 'pett-componentes';
import { PettFieldDate } from 'pett-componentes';
import { PettFieldDrop } from 'pett-componentes';
import { PettFieldLoc } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettModal } from 'pett-componentes';

import Api from '../../Api';
import { AuthContext } from '../../Contextos/Auth';
import { useLocalizar, CLIENTES, LOCAIS, MAILINGS, MOTIVOS, TURMAS, VENDEDORES } from '../../Hooks/useLocalizar';
import { useRelatorio } from '../../Hooks/useRelatorio';
import ClientesLoc from '../../Componentes/Localizadores/ClientesLoc';
import LocaisLoc from '../../Componentes/Localizadores/LocaisLoc';
import MailingsLoc from '../../Componentes/Localizadores/MailingsLoc';
import MotivosLoc from '../../Componentes/Localizadores/MotivosLoc';
import TurmasLoc from '../../Componentes/Localizadores/TurmasLoc';
import VendedoresLoc from '../../Componentes/Localizadores/VendedoresLoc';
import { selectMeses, selectSimNaoIndefinido, selectStatusMatricula, selectTipoMatricula } from '../../Combox';
import { formatarDataFb, primeiroDiaMes, tratarCatch, ultimoDiaMes } from '../../Funcoes';

const mapaClientes = { MAT_CLIENTE: 'CLI_CODIGO', CLI_NOME: 'CLI_NOME' };
const mapaTurmas = { MAT_TURMA: 'TUR_CODIGO', TUR_DESCRICAO: 'TUR_DESCRICAO' };
const mapaVendedores = { VENDEDOR: 'VEN_CODIGO', VEN_NOME: 'VEN_NOME' };
const mapaMotivos = { MAT_DESISTENCIA: 'MOT_CODIGO', MOT_DESCRICAO: 'MOT_DESCRICAO' };
const mapaMailings = { CLI_MAILING: 'MAI_CODIGO', MAI_DESCRICAO: 'MAI_DESCRICAO' };
const mapaLocais = { LOCAL: 'LCA_CODIGO', LCA_DESCRICAO: 'LCA_DESCRICAO' };

// mesma ordem do ComboBox4 do MatriculasRel do Firenet (rel19 = Contrato, nao portado). Os filtros de cada um seguem o
// MatriculasRelatorio do Phill: ANO = periodo e ano da turma; VENDEDOR = vendedor da matricula; PROFESSOR = professor da turma.
const relatorios = [
    { value: 'rel01', label: '01 - Matrículas no período por vendedor',                 filtros: ['PERIODO', 'VENDEDOR', 'STATUS', 'TIPO', 'ANO'] },
    { value: 'rel02', label: '02 - Matrículas no período por turma',                    filtros: ['PERIODO', 'TURMA', 'STATUS', 'TIPO', 'ANO'] },
    { value: 'rel03', label: '03 - Matrículas no período por professor',                filtros: ['PERIODO', 'TURMA', 'PROFESSOR', 'STATUS', 'TIPO', 'ANO'] },
    { value: 'rel04', label: '04 - Matrículas com término da turma no período',         filtros: ['PERIODO', 'ANO'] },
    { value: 'rel05', label: '05 - Contas a receber analítico (só venda)',               filtros: ['PERIODO', 'STATUS', 'ANO'] },
    { value: 'rel06', label: '06 - Contas a receber analítico (só venda material)',      filtros: ['PERIODO', 'STATUS', 'ANO'] },
    { value: 'rel07', label: '07 - Matrículas duplicadas',                               filtros: [] },
    { value: 'rel08', label: '08 - Matrículas com venda não entregue',                   filtros: ['PERIODO', 'STATUS', 'ANO'] },
    { value: 'rel09', label: '09 - Matrículas com venda de material não entregue',       filtros: ['PERIODO', 'STATUS', 'ANO'] },
    { value: 'rel10', label: '10 - Venda de material não entregue com visto',            filtros: ['PERIODO', 'STATUS', 'TURMA', 'ANO'] },
    { value: 'rel11', label: '11 - Matrículas no período por convênio',                 filtros: ['PERIODO', 'STATUS', 'CONVENIO'] },
    { value: 'rel12', label: '12 - Alunos com mais de uma matrícula ativa',              filtros: [] },
    { value: 'rel13', label: '13 - Percentual de desconto',                              filtros: ['PERIODO', 'TURMA', 'STATUS', 'ANO'] },
    { value: 'rel14', label: '14 - Alunos aniversariantes',                              filtros: ['MES', 'PROFESSOR', 'ANO'] },
    { value: 'rel15', label: '15 - Matrículas no período por motivo de desistência',     filtros: ['PERIODO', 'TURMA', 'PROFESSOR', 'MOTIVO', 'STATUS', 'ANO'] },
    { value: 'rel16', label: '16 - Matrículas no período por mailing',                   filtros: ['PERIODO', 'TURMA', 'VENDEDOR', 'MAILING', 'STATUS', 'TIPO', 'ANO'] },
    { value: 'rel17', label: '17 - Histórico do aluno',                                  filtros: ['CLIENTE', 'ANO'] },
    { value: 'rel18', label: '18 - Histórico do aluno por turma',                        filtros: ['TURMA', 'ANO'] },
    { value: 'rel20', label: '20 - Matrículas no período por local de trabalho',         filtros: ['PERIODO', 'TURMA', 'PROFESSOR', 'LOCAL', 'STATUS', 'ANO'] },
    { value: 'rel21', label: '21 - Matrículas no período por local onde estuda',         filtros: ['PERIODO', 'TURMA', 'PROFESSOR', 'LOCAL', 'STATUS', 'ANO'] },
    { value: 'rel22', label: '22 - Matrículas sem venda de material',                    filtros: ['PERIODO', 'STATUS', 'ANO'] },
    { value: 'rel23', label: '23 - Matrículas sem notas do tipo',                        filtros: ['AVALIACAO', 'PROFESSOR', 'STATUS', 'ANO'] },
    { value: 'rel24', label: '24 - Matrículas por condição de pagamento',                filtros: ['PROFESSOR', 'STATUS', 'ANO'] },
    { value: 'rel25', label: '25 - Alunos aprovados e reprovados',                       filtros: ['TURMA', 'PROFESSOR', 'STATUS', 'TIPO', 'APROVADO', 'ANO'] },
    { value: 'rel26', label: '26 - Matrículas no período com endereço',                  filtros: ['PERIODO', 'VENDEDOR', 'STATUS', 'ANO'] },
    { value: 'rel27', label: '27 - E-mails dos alunos',                                  filtros: ['PERIODO', 'STATUS', 'ANO'] },
];

const statusMatricula = [{ value: '', label: 'TODAS' }, ...selectStatusMatricula];
const tiposMatricula = [{ value: '', label: 'TODOS' }, ...selectTipoMatricula];
const aprovados = [{ value: '', label: 'TODOS' }, ...selectSimNaoIndefinido];

// props: showModal, onCloseModal e, da matricula da tela (ja vem nos filtros), cliente/nomeCliente e turma/descricaoTurma.
function MatriculasRel(props) {
    const { showModal, onCloseModal } = props;
    const { logout, empresaSelecionada } = useContext(AuthContext);
    const { localizar, selecionar } = useLocalizar();
    const { imprimir } = useRelatorio('firenet/matriculas', 'MatriculasRel imprimir');
    const [ loc, setLoc ] = useState('');
    const [ tiposAvaliacao, setTiposAvaliacao ] = useState([]);
    const [ filtros, setFiltros ] = useState({
        CODIGO: 'rel01',
        DATAINICIAL: formatarDataFb(primeiroDiaMes()),
        DATAFINAL: formatarDataFb(ultimoDiaMes()),
        MAT_STATUS: '',
        MAT_TIPOMATRICULA: '',
        MAT_APROVADO: '',
        MAT_CONTABILIZAR: 'S',
        TUR_PERIODO: '',
        TUR_ANO: '',
        MAT_TURMA: '',
        TUR_DESCRICAO: '',
        VENDEDOR: '',
        VEN_NOME: '',
        MAT_DESISTENCIA: '',
        MOT_DESCRICAO: '',
        CLI_MAILING: '',
        MAI_DESCRICAO: '',
        LOCAL: '',
        LCA_DESCRICAO: '',
        MAT_CLIENTE: '',
        CLI_NOME: '',
        AVA_TIPO: '',
        MES: String(new Date().getMonth() + 1),
    });

    const usados = relatorios.find((r) => r.value===filtros.CODIGO)?.filtros ?? [];
    const usa = (filtro) => usados.includes(filtro);
    const usaVendedor = usa('VENDEDOR') || usa('PROFESSOR');
    const rotuloVendedor = usa('PROFESSOR') ? 'PROFESSOR' : 'VENDEDOR';

    useEffect(() => {
        if (!showModal) return;
        // a matricula da tela entra no filtro ao abrir.
        if (props.cliente) setFiltros((f) => ({ ...f, MAT_CLIENTE: String(props.cliente), CLI_NOME: props.nomeCliente ?? '' }));
        if (props.turma) setFiltros((f) => ({ ...f, MAT_TURMA: String(props.turma), TUR_DESCRICAO: props.descricaoTurma ?? '' }));
        if (tiposAvaliacao.length===0) carregarTipos();
        //eslint-disable-next-line
    }, [showModal]);

    async function carregarTipos() {
        const formData = new FormData();
        formData.set('op', 'listar');
        formData.set('empresa', empresaSelecionada.value);
        formData.set('pagina', 1);
        try {
            const response = await Api.post('firenet/avaliacoestipos', formData);
            if (response.data.erro === 'S') throw response;
            setTiposAvaliacao(response.data.msg.map((t) => ({ value: String(t.AVT_CODIGO), label: t.AVT_DESCRICAO })));
        } catch (error) {
            tratarCatch('MatriculasRel tipos', error, logout);
        }
    }

    function fecharLoc(data, mapa) {
        selecionar(data, setFiltros, mapa);
        setLoc('');
    }

    function gerar() {
        // op = relNN (substitui o op=relatorio do useRelatorio). Filtro que o relatorio nao usa vai vazio.
        const tipo = tiposAvaliacao.find((t) => t.value===filtros.AVA_TIPO);
        imprimir({
            op: filtros.CODIGO,
            DATAINICIAL: usa('PERIODO') ? formatarDataFb(filtros.DATAINICIAL) : '',
            DATAFINAL: usa('PERIODO') ? formatarDataFb(filtros.DATAFINAL) : '',
            MAT_STATUS: usa('STATUS') ? filtros.MAT_STATUS : '',
            MAT_TIPOMATRICULA: usa('TIPO') ? filtros.MAT_TIPOMATRICULA : '',
            MAT_APROVADO: usa('APROVADO') ? filtros.MAT_APROVADO : '',
            MAT_CONTABILIZAR: usa('CONVENIO') ? filtros.MAT_CONTABILIZAR : '',
            TUR_PERIODO: usa('ANO') ? filtros.TUR_PERIODO : '',
            TUR_ANO: usa('ANO') ? filtros.TUR_ANO : '',
            MAT_TURMA: usa('TURMA') ? filtros.MAT_TURMA : '',
            VENDEDOR: usaVendedor ? filtros.VENDEDOR : '',
            MAT_DESISTENCIA: usa('MOTIVO') ? filtros.MAT_DESISTENCIA : '',
            CLI_MAILING: usa('MAILING') ? filtros.CLI_MAILING : '',
            LOCAL: usa('LOCAL') ? filtros.LOCAL : '',
            MAT_CLIENTE: usa('CLIENTE') ? filtros.MAT_CLIENTE : '',
            AVA_TIPO: usa('AVALIACAO') ? filtros.AVA_TIPO : '',
            AVT_DESCRICAO: usa('AVALIACAO') ? (tipo?.label ?? '') : '',
            MES: usa('MES') ? filtros.MES : '',
        });
    }

    return <>
        <PettModal show={showModal} title="Relatórios de Matrículas" fechar={false} size="lg">
            <div className="row g-1 mb-1">
                <PettFieldDrop size="col-12" label="RELATÓRIO" name="CODIGO" value={filtros.CODIGO} set={setFiltros} options={relatorios}/>
            </div>
            <div className="row g-1 mb-1">
                <PettFieldDate size="col-md-3 col-6" label="DATA INICIAL" name="DATAINICIAL" value={filtros.DATAINICIAL} set={setFiltros} disabled={!usa('PERIODO')}/>
                <PettFieldDate size="col-md-3 col-6" label="DATA FINAL" name="DATAFINAL" value={filtros.DATAFINAL} set={setFiltros} disabled={!usa('PERIODO')}/>
                <PettFieldText size="col-md-3 col-6" label="PERÍODO DA TURMA" name="TUR_PERIODO" value={filtros.TUR_PERIODO} set={setFiltros} keyfilter="int" readOnly={!usa('ANO')} disabled={!usa('ANO')}/>
                <PettFieldText size="col-md-3 col-6" label="ANO DA TURMA" name="TUR_ANO" value={filtros.TUR_ANO} set={setFiltros} keyfilter="int" maxLength={4} readOnly={!usa('ANO')} disabled={!usa('ANO')}/>
            </div>
            <div className="row g-1 mb-1">
                <PettFieldDrop size="col-md-3 col-6" label="STATUS" name="MAT_STATUS" value={filtros.MAT_STATUS} set={setFiltros} options={statusMatricula} disabled={!usa('STATUS')}/>
                <PettFieldDrop size="col-md-3 col-6" label="TIPO" name="MAT_TIPOMATRICULA" value={filtros.MAT_TIPOMATRICULA} set={setFiltros} options={tiposMatricula} disabled={!usa('TIPO')}/>
                <PettFieldDrop size="col-md-3 col-6" label="APROVADO" name="MAT_APROVADO" value={filtros.MAT_APROVADO} set={setFiltros} options={aprovados} disabled={!usa('APROVADO')}/>
                <PettFieldDrop size="col-md-3 col-6" label="CONVÊNIO" name="MAT_CONTABILIZAR" value={filtros.MAT_CONTABILIZAR} set={setFiltros} options={selectSimNaoIndefinido} disabled={!usa('CONVENIO')}/>
            </div>
            <div className="row g-1 mb-1">
                <PettFieldLoc size="col-md-2 col-4" label="TURMA" name="MAT_TURMA" value={filtros.MAT_TURMA} set={setFiltros} keyfilter="int" onClick={() => setLoc('turmas')} onBlur={(e) => localizar(TURMAS, e.target.value, setFiltros, mapaTurmas)} readOnly={!usa('TURMA')} disabled={!usa('TURMA')}/>
                <PettFieldText size="col-md-4 col-8" label="DESCRIÇÃO TURMA" name="TUR_DESCRICAO" value={filtros.TUR_DESCRICAO} readOnly disabled/>
                <PettFieldLoc size="col-md-2 col-4" label={rotuloVendedor} name="VENDEDOR" value={filtros.VENDEDOR} set={setFiltros} keyfilter="int" onClick={() => setLoc('vendedores')} onBlur={(e) => localizar(VENDEDORES, e.target.value, setFiltros, mapaVendedores)} readOnly={!usaVendedor} disabled={!usaVendedor}/>
                <PettFieldText size="col-md-4 col-8" label={'NOME ' + rotuloVendedor} name="VEN_NOME" value={filtros.VEN_NOME} readOnly disabled/>
            </div>
            <div className="row g-1 mb-1">
                <PettFieldLoc size="col-md-2 col-4" label="ALUNO" name="MAT_CLIENTE" value={filtros.MAT_CLIENTE} set={setFiltros} keyfilter="int" onClick={() => setLoc('clientes')} onBlur={(e) => localizar(CLIENTES, e.target.value, setFiltros, mapaClientes)} readOnly={!usa('CLIENTE')} disabled={!usa('CLIENTE')}/>
                <PettFieldText size="col-md-4 col-8" label="NOME ALUNO" name="CLI_NOME" value={filtros.CLI_NOME} readOnly disabled/>
                <PettFieldLoc size="col-md-2 col-4" label="MOTIVO" name="MAT_DESISTENCIA" value={filtros.MAT_DESISTENCIA} set={setFiltros} keyfilter="int" onClick={() => setLoc('motivos')} onBlur={(e) => localizar(MOTIVOS, e.target.value, setFiltros, mapaMotivos)} readOnly={!usa('MOTIVO')} disabled={!usa('MOTIVO')}/>
                <PettFieldText size="col-md-4 col-8" label="DESCRIÇÃO MOTIVO" name="MOT_DESCRICAO" value={filtros.MOT_DESCRICAO} readOnly disabled/>
            </div>
            <div className="row g-1 mb-1">
                <PettFieldLoc size="col-md-2 col-4" label="MAILING" name="CLI_MAILING" value={filtros.CLI_MAILING} set={setFiltros} keyfilter="int" onClick={() => setLoc('mailings')} onBlur={(e) => localizar(MAILINGS, e.target.value, setFiltros, mapaMailings)} readOnly={!usa('MAILING')} disabled={!usa('MAILING')}/>
                <PettFieldText size="col-md-4 col-8" label="DESCRIÇÃO MAILING" name="MAI_DESCRICAO" value={filtros.MAI_DESCRICAO} readOnly disabled/>
                <PettFieldLoc size="col-md-2 col-4" label={filtros.CODIGO==='rel21' ? 'LOCAL ONDE ESTUDA' : 'LOCAL DE TRABALHO'} name="LOCAL" value={filtros.LOCAL} set={setFiltros} keyfilter="int" onClick={() => setLoc('locais')} onBlur={(e) => localizar(LOCAIS, e.target.value, setFiltros, mapaLocais)} readOnly={!usa('LOCAL')} disabled={!usa('LOCAL')}/>
                <PettFieldText size="col-md-4 col-8" label="DESCRIÇÃO LOCAL" name="LCA_DESCRICAO" value={filtros.LCA_DESCRICAO} readOnly disabled/>
            </div>
            <div className="row g-1 mb-1">
                <PettFieldDrop size="col-md-6 col-12" label="TIPO DE AVALIAÇÃO" name="AVA_TIPO" value={filtros.AVA_TIPO} set={setFiltros} options={tiposAvaliacao} disabled={!usa('AVALIACAO')}/>
                <PettFieldDrop size="col-md-6 col-12" label="MÊS DE ANIVERSÁRIO" name="MES" value={filtros.MES} set={setFiltros} options={selectMeses} disabled={!usa('MES')}/>
            </div>

            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-end gap-1">
                    <PettButton caption="Gerar" icone="checkmark" click={gerar}/>
                    <PettButton caption="Cancelar" icone="cancel" click={() => onCloseModal()}/>
                </div>
            </PettModal.Footer>
        </PettModal>

        <TurmasLoc todas showModal={loc==='turmas'} onCloseModal={(data) => fecharLoc(data, mapaTurmas)}/>
        <VendedoresLoc showModal={loc==='vendedores'} onCloseModal={(data) => fecharLoc(data, mapaVendedores)}/>
        <ClientesLoc showModal={loc==='clientes'} onCloseModal={(data) => fecharLoc(data, mapaClientes)}/>
        <MotivosLoc showModal={loc==='motivos'} onCloseModal={(data) => fecharLoc(data, mapaMotivos)}/>
        <MailingsLoc showModal={loc==='mailings'} onCloseModal={(data) => fecharLoc(data, mapaMailings)}/>
        <LocaisLoc showModal={loc==='locais'} onCloseModal={(data) => fecharLoc(data, mapaLocais)}/>
    </>
}

export default MatriculasRel;
