//Atualizacoes:
//2026.12.15 - Criada a partir do FormTurmas do Firenet (rota firenet/turmas do Phill, modulo Escolar): cadastro, baixar/reabrir,
//             calendario (gerar, inserir/alterar/eliminar data, ajustar lista de chamada), chamadas (Chamadas.jsx), conteudos
//             (Conteudos.jsx) e alunos da turma (TurmasAlunos.jsx).
//2026.12.15 - Relatorios (TurmasRel.jsx), notas de avaliacao e de exercicio (TurmasNotas.jsx) e as rotinas gerais da listagem:
//             gerar todos os calendarios (so turmas abertas) e ajustar os alunos em todas as chamadas.
//2026.12.15 - Listagem em ordem decrescente de codigo (no Phill) e status com badge.
//2026.12.16 - Opcoes de cada data do calendario com icones na linha (sem o PettMenuPop).
//2026.12.16 - Dias da semana: campo VEZES antes do switch, centralizados na vertical.
//2026.12.16 - Quantidade de matriculas centralizada na vertical na barra do calendario.
//2026.12.16 - Coluna Chamada do calendario com badge (aberta azul, fechada verde).
//2026.12.17 - Abre com a ultima pesquisa do usuario e grava a pesquisa ao pesquisar e ao limpar (usePesquisaSalva, tabela SQLS).
import { useContext, useEffect, useState } from 'react';
import { Link } from 'react-router-dom';

import { PettBadge } from 'pett-componentes';
import { PettButton } from 'pett-componentes';
import { PettColumn } from 'pett-componentes';
import { PettFieldDate } from 'pett-componentes';
import { PettFieldDrop } from 'pett-componentes';
import { PettFieldFloat } from 'pett-componentes';
import { PettFieldLoc } from 'pett-componentes';
import { PettFieldMask } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettFieldTextArea } from 'pett-componentes';
import { PettGrid } from 'pett-componentes';
import { PettIcon } from 'pett-componentes';
import { PettIf } from 'pett-componentes';
import { PettMensagem } from 'pett-componentes';
import { PettModal } from 'pett-componentes';
import { PettSwitch } from 'pett-componentes';
import { PettTab } from 'pett-componentes';
import { PettTabPanel } from 'pett-componentes';

import Api from '../../Api';
import { AuthContext } from '../../Contextos/Auth';
import { useListagem } from '../../Hooks/useListagem';
import { usePesquisaSalva } from '../../Hooks/usePesquisaSalva';
import { useLocalizar, CURSOS, VENDEDORES } from '../../Hooks/useLocalizar';
import { useTabela } from '../../Hooks/useTabela';
import AtualizadoPor from '../../Componentes/AtualizadoPor';
import BarraOpcoes from '../../Componentes/BarraOpcoes';
import BarraSuperior from '../../Componentes/BarraSuperior';
import Chamadas from './Chamadas';
import ColunaCentral from '../../Componentes/ColunaCentral';
import Conteudos from './Conteudos';
import CursosLoc from '../../Componentes/Localizadores/CursosLoc';
import Loading from '../../Componentes/Loading';
import Rodape from '../../Componentes/Rodape';
import Sentinela from '../../Componentes/Sentinela';
import TurmasAlunos from './TurmasAlunos';
import TurmasNotas from './TurmasNotas';
import TurmasRel from './TurmasRel';
import VendedoresLoc from '../../Componentes/Localizadores/VendedoresLoc';
import { selectStatusTurma, selectTipoCalendario } from '../../Combox';
import { formatarDataStr, formatarDataStr2, tratarCatch } from '../../Funcoes';

const mapaCursos     = { TUR_CURSO: 'CUR_CODIGO', CUR_DESCRICAO: 'CUR_DESCRICAO' };
const mapaVendedores = { TUR_PROFESSOR: 'VEN_CODIGO', VEN_NOME: 'VEN_NOME' };

const statusPesquisa = [{ value: '', label: 'TODAS' }, ...selectStatusTurma];

const diasSemana = ['DOMINGO', 'SEGUNDA-FEIRA', 'TERÇA-FEIRA', 'QUARTA-FEIRA', 'QUINTA-FEIRA', 'SEXTA-FEIRA', 'SÁBADO'];

const pesquisaVazia = { TUR_CODIGO: '', TUR_DESCRICAO: '', VEN_NOME: '', TUR_STATUS: 'A' };

// padroes do AfterInsert da TBTurmas do Firenet (ano, inicio e hora aula vem da op parametros).
const vazio = {
    TUR_CODIGO: '',
    TUR_DTCADASTRO: '',
    TUR_DESCRICAO: '',
    TUR_ANO: '',
    TUR_PERIODO: '',
    TUR_STATUS: 'A',
    TUR_CURSO: '',
    CUR_DESCRICAO: '',
    TUR_PROFESSOR: '',
    VEN_NOME: '',
    TUR_DTINICIO: '',
    TUR_DTTERMINO: '',
    TUR_ENCONTROS: 0,
    TUR_HORAAULA: '',
    TUR_CARGAHORARIA: '',
    TUR_MEDIAMINIMA: 0,
    TUR_HORARIO: '',
    TUR_SALA: '',
    TUR_FERIASINICIO: '',
    TUR_FERIASTERMINO: '',
    TUR_DOMINGO: 'N', TUR_DOMINGOVEZES: 0,
    TUR_SEGUNDA: 'N', TUR_SEGUNDAVEZES: 0,
    TUR_TERCA: 'N',   TUR_TERCAVEZES: 0,
    TUR_QUARTA: 'N',  TUR_QUARTAVEZES: 0,
    TUR_QUINTA: 'N',  TUR_QUINTAVEZES: 0,
    TUR_SEXTA: 'N',   TUR_SEXTAVEZES: 0,
    TUR_SABADO: 'N',  TUR_SABADOVEZES: 0,
    TUR_OBSERVACOES: '',
    CALENDARIO: [],
    QTDEALUNOS: 0,
};

// Campos enviados ao salvar (a hora aula vai como hh:mm).
const transformarDados = (dados) => ({
    TUR_CODIGO: dados.TUR_CODIGO || '',
    TUR_DESCRICAO: dados.TUR_DESCRICAO || '',
    TUR_ANO: dados.TUR_ANO || '',
    TUR_PERIODO: dados.TUR_PERIODO || '',
    TUR_CURSO: dados.TUR_CURSO || '',
    TUR_PROFESSOR: dados.TUR_PROFESSOR || '',
    TUR_DTINICIO: dados.TUR_DTINICIO || '',
    TUR_ENCONTROS: dados.TUR_ENCONTROS ?? 0,
    TUR_HORAAULA: (dados.TUR_HORAAULA || '').slice(0, 5),
    TUR_MEDIAMINIMA: dados.TUR_MEDIAMINIMA ?? 0,
    TUR_HORARIO: dados.TUR_HORARIO || '',
    TUR_SALA: dados.TUR_SALA || '',
    TUR_FERIASINICIO: dados.TUR_FERIASINICIO || '',
    TUR_FERIASTERMINO: dados.TUR_FERIASTERMINO || '',
    TUR_DOMINGO: dados.TUR_DOMINGO || 'N', TUR_DOMINGOVEZES: dados.TUR_DOMINGOVEZES ?? 0,
    TUR_SEGUNDA: dados.TUR_SEGUNDA || 'N', TUR_SEGUNDAVEZES: dados.TUR_SEGUNDAVEZES ?? 0,
    TUR_TERCA: dados.TUR_TERCA || 'N',     TUR_TERCAVEZES: dados.TUR_TERCAVEZES ?? 0,
    TUR_QUARTA: dados.TUR_QUARTA || 'N',   TUR_QUARTAVEZES: dados.TUR_QUARTAVEZES ?? 0,
    TUR_QUINTA: dados.TUR_QUINTA || 'N',   TUR_QUINTAVEZES: dados.TUR_QUINTAVEZES ?? 0,
    TUR_SEXTA: dados.TUR_SEXTA || 'N',     TUR_SEXTAVEZES: dados.TUR_SEXTAVEZES ?? 0,
    TUR_SABADO: dados.TUR_SABADO || 'N',   TUR_SABADOVEZES: dados.TUR_SABADOVEZES ?? 0,
    TUR_OBSERVACOES: dados.TUR_OBSERVACOES || '',
});

const textoStatus = (rowData) => rowData.TUR_STATUS==='B'
    ? <PettBadge variant="neutral" contador={false}>BAIXADA</PettBadge>
    : <PettBadge variant="green" contador={false}>ABERTA</PettBadge>;
const textoChamada = (rowData) => rowData.CAL_STATUSCHAMADA==='F'
    ? <PettBadge variant="green" contador={false}>FECHADA</PettBadge>
    : <PettBadge variant="blue" contador={false}>ABERTA</PettBadge>;
const textoDiaSemana = (rowData) => rowData.CAL_DATA ? diasSemana[new Date(rowData.CAL_DATA + 'T12:00:00').getDay()] : '';

const dataVazia = { CAL_CODIGO: '', CAL_DATA: '', CAL_TIPO: 'NORMAL' };

function Turmas() {
    const { logout, empresaSelecionada } = useContext(AuthContext);
    const { localizar, selecionar } = useLocalizar();
    const { listagem, setListagem, carregando, carregarMais, final, listar, erro } = useListagem('firenet/turmas', 'Turmas listar', logout);
    const { pesquisa, setPesquisa, carregarPesquisa, gravarPesquisa } = usePesquisaSalva('Turmas', pesquisaVazia);
    const [ aba, setAba ] = useState(0);
    const [ showCursosLoc, setShowCursosLoc ] = useState(false);
    const [ showVendedoresLoc, setShowVendedoresLoc ] = useState(false);
    const [ showAlunos, setShowAlunos ] = useState(false);
    const [ showData, setShowData ] = useState(false);
    const [ dataCal, setDataCal ] = useState(dataVazia);
    const [ chamada, setChamada ] = useState(null);
    const [ conteudos, setConteudos ] = useState(null);
    const [ showRel, setShowRel ] = useState(false);
    const [ notas, setNotas ] = useState(null);
    const [ resultados, setResultados ] = useState(null);

    const {
        cancelarEdicao,
        cancelarInsercao,
        carregandoRegistro,
        disableFields,
        editar,
        excluir,
        inserir,
        operacao,
        registro: turma,
        salvar,
        setOperacao,
        setRegistro: setTurma,
        visualizar,
    } = useTabela('firenet/turmas', vazio, 'TUR_CODIGO', 'TUR_DESCRICAO', transformarDados);

    const aberta = turma.TUR_STATUS !== 'B';
    const calendario = turma.CALENDARIO ?? [];

    // Handlers que chamam os métodos do Hook passando contexto local
    const hSalvar    = () => salvar(listagem, setListagem);
    const hExcluir   = () => excluir(turma, () => listar(pesquisa, true));
    const hEditar    = () => editar(turma);
    const hListagem  = () => setOperacao('listar');
    const hPesquisar = () => { setOperacao('listar'); gravarPesquisa(pesquisa); listar(pesquisa, true); }

    useEffect(() => {
        listar(carregarPesquisa(), true);
    },[]);

    function reset() {
        setPesquisa(pesquisaVazia);
        gravarPesquisa(pesquisaVazia);
        listar(pesquisaVazia, true);
    };

    const onRowSelect = (event) => {
        setAba(0);
        visualizar(event.TUR_CODIGO);
    };

    // Novo: padroes que dependem da base (ano, inicio e PAR_HORAAULA).
    async function novo() {
        const formData = new FormData();
        formData.set('op', 'parametros');
        formData.set('empresa', empresaSelecionada.value);
        let padroes = {};
        try {
            const response = await Api.post('firenet/turmas', formData);
            if (response.data.erro === 'S') throw response;
            const { TUR_ANO, TUR_DTINICIO, TUR_HORAAULA } = response.data.msg;
            padroes = { TUR_ANO, TUR_DTINICIO, TUR_HORAAULA };
        } catch (error) {
            tratarCatch('Turmas parametros', error, logout);
        }
        setAba(0);
        inserir(padroes);
    }

    // ops da turma que devolvem a turma inteira (com o calendario); o aviso, quando vem, aparece numa mensagem.
    async function executar(op, campos = {}) {
        const formData = new FormData();
        formData.set('op', op);
        formData.set('empresa', empresaSelecionada.value);
        formData.set('TUR_CODIGO', turma.TUR_CODIGO);
        Object.keys(campos).forEach((key) => formData.set(key, campos[key] ?? ''));
        try {
            PettMensagem.carregando('Processando...', 'Aguarde...');
            const response = await Api.post('firenet/turmas', formData);
            PettMensagem.fechar();
            if (response.data.erro === 'S') throw response;
            setTurma(response.data.msg);
            setListagem(prev => prev.map(item => item.TUR_CODIGO === turma.TUR_CODIGO ? { ...item, ...response.data.msg } : item));
            if (response.data.aviso) PettMensagem.sucesso('Turma', response.data.aviso);
            return true;
        } catch (error) {
            PettMensagem.fechar();
            tratarCatch('Turmas '+op, error, logout);
            return false;
        }
    }

    async function baixar() {
        if (await PettMensagem.confirmar('Baixar turma', `Confirma a baixa da turma ${turma.TUR_DESCRICAO}?`)) executar('baixar');
    }

    async function reabrir() {
        if (await PettMensagem.confirmar('Reabrir turma', `Confirma a reabertura da turma ${turma.TUR_DESCRICAO}?`)) executar('reabrir');
    }

    async function gerarCalendario() {
        const aviso = calendario.length > 0 ? ' O calendário atual será apagado, com as chamadas e os conteúdos de cada data.' : '';
        if (await PettMensagem.confirmar('Gerar calendário', 'Confirma a geração do calendário desta turma?' + aviso)) {
            if (await executar('gerarcalendario')) setAba(1);
        }
    }

    async function ajustarChamada() {
        if (await PettMensagem.confirmar('Ajustar lista de chamada', 'Inclui os alunos que faltam nas chamadas, tira os de outras turmas e apaga os repetidos. Confirma?'))
            executar('ajustarchamada');
    }

    // rotinas gerais (todas as turmas), da listagem.
    async function gerarTodos() {
        if (!await PettMensagem.confirmar('Gerar todos os calendários', 'Refaz o calendário de todas as turmas abertas. Os calendários atuais serão apagados, com as chamadas e os conteúdos de cada data. Confirma?')) return;
        const formData = new FormData();
        formData.set('op', 'gerartodos');
        formData.set('empresa', empresaSelecionada.value);
        try {
            PettMensagem.carregando('Gerando calendários...', 'Aguarde...');
            const response = await Api.post('firenet/turmas', formData);
            PettMensagem.fechar();
            if (response.data.erro === 'S') throw response;
            setResultados({ aviso: response.data.aviso, lista: response.data.msg });
            listar(pesquisa, true);
        } catch (error) {
            PettMensagem.fechar();
            tratarCatch('Turmas gerartodos', error, logout);
        }
    }

    async function ajustarTodas() {
        if (!await PettMensagem.confirmar('Ajustar alunos nas chamadas', 'Em todas as turmas: inclui os alunos que faltam nas chamadas, tira os de outras turmas e apaga os repetidos. Confirma?')) return;
        const formData = new FormData();
        formData.set('op', 'ajustartodas');
        formData.set('empresa', empresaSelecionada.value);
        try {
            PettMensagem.carregando('Ajustando chamadas...', 'Aguarde...');
            const response = await Api.post('firenet/turmas', formData);
            PettMensagem.fechar();
            if (response.data.erro === 'S') throw response;
            PettMensagem.sucesso('Ajustar alunos nas chamadas', response.data.msg);
        } catch (error) {
            PettMensagem.fechar();
            tratarCatch('Turmas ajustartodas', error, logout);
        }
    }

    function abrirData(item) {
        setDataCal(item ? { CAL_CODIGO: item.CAL_CODIGO, CAL_DATA: item.CAL_DATA, CAL_TIPO: item.CAL_TIPO || 'NORMAL' } : dataVazia);
        setShowData(true);
    }

    async function salvarData() {
        const ok = dataCal.CAL_CODIGO
            ? await executar('dataatualizar', dataCal)
            : await executar('datainserir', { CAL_DATA: dataCal.CAL_DATA, CAL_TIPO: dataCal.CAL_TIPO });
        if (ok) setShowData(false);
    }

    async function eliminarData(item) {
        if (await PettMensagem.confirmar('Eliminar data', `Eliminar o encontro ${item.CAL_CONTADOR}, dia ${formatarDataStr(item.CAL_DATA)}? A chamada e os conteúdos da data também serão apagados.`))
            executar('dataexcluir', { CAL_CODIGO: item.CAL_CODIGO });
    }

    // depois da chamada ou dos conteudos, recarrega para atualizar os contadores do calendario.
    function aposModal(alterou) {
        if (alterou) visualizar(turma.TUR_CODIGO);
    }

    // opcoes da data (o clique na linha abre a chamada; os icones nao propagam o clique).
    const opcoesRegistro = (r) => (
        <div className="d-flex justify-content-center align-items-center gap-1" onClick={(e) => e.stopPropagation()}>
            <Link to="" onClick={() => setChamada(r)} title="Chamada"><PettIcon name="crowd"/></Link>
            <Link to="" onClick={() => setConteudos(r)} title="Conteúdos"><PettIcon name="training"/></Link>
            {aberta && <Link to="" onClick={() => abrirData(r)} title="Alterar data"><PettIcon name="pencil"/></Link>}
            {aberta && <Link to="" onClick={() => eliminarData(r)} title="Eliminar data"><PettIcon name="trash"/></Link>}
        </div>
    );
    return <>
        <BarraSuperior />
        <BarraOpcoes titulo="Cadastro de Turmas" linkBack="/">
            <PettButton caption="Localizar"  icone="search"    click={hListagem}                 condicional={operacao==="visualizar"}/>
            <PettButton caption="Novo"       icone="plus"      click={novo}                      condicional={operacao==="visualizar" || operacao==="listar"}/>
            <PettButton caption="Excluir"    icone="minus"     click={hExcluir}                  condicional={operacao==="visualizar"}/>
            <PettButton caption="Editar"     icone="pencil"    click={hEditar}                   condicional={operacao==="visualizar"}/>
            <PettButton caption="Alunos"     icone="eye"       click={() => setShowAlunos(true)} condicional={operacao==="visualizar"}/>
            <PettButton caption="Relatórios" icone="print"     click={() => setShowRel(true)}    condicional={operacao==="visualizar" || operacao==="listar"}/>
            <PettButton caption="Rotinas"    icone="pencil"    condicional={operacao==="listar"} menu={[
                { rotulo: 'Gerar todos os calendários', onClick: gerarTodos },
                { rotulo: 'Ajustar alunos em todas as chamadas', onClick: ajustarTodas },
            ]}/>
            <PettButton caption="Opções"     icone="opened_folder"    condicional={operacao==="visualizar"} menu={[
                { rotulo: 'Gerar calendário', onClick: gerarCalendario, disabled: !aberta },
                { rotulo: 'Inserir data no calendário', onClick: () => abrirData(null), disabled: !aberta || calendario.length===0 },
                { rotulo: 'Ajustar lista de chamada', onClick: ajustarChamada, disabled: calendario.length===0 },
                { divisor: true },
                { rotulo: 'Notas de avaliação', onClick: () => setNotas('avaliacao'), disabled: !turma.QTDEALUNOS },
                { rotulo: 'Notas de exercício', onClick: () => setNotas('exercicio'), disabled: !turma.QTDEALUNOS },
                { divisor: true },
                { rotulo: 'Baixar turma', onClick: baixar, disabled: !aberta },
                { rotulo: 'Reabrir turma', onClick: reabrir, disabled: aberta },
            ]}/>
            <PettButton caption="Salvar"     icone="checkmark" click={hSalvar}                   condicional={operacao==="inserir" || operacao==="atualizar"}/>
            <PettButton caption="Cancelar"   icone="cancel"    click={cancelarInsercao}          condicional={operacao==="inserir"}/>
            <PettButton caption="Cancelar"   icone="cancel"    click={cancelarEdicao}            condicional={operacao==="atualizar"}/>
            <AtualizadoPor usuario={turma.TUR_USUARIO} data={turma.TUR_DTATUALIZACAO} hora={turma.TUR_HRATUALIZACAO} condicional={operacao==="visualizar"}/>
        </BarraOpcoes>

        <PettIf condicional={operacao==="inserir" || operacao==="atualizar" || operacao==="visualizar"}>
            <ColunaCentral left="false" right="false" className="container-fluid pt-3">
                <Loading status={carregandoRegistro}/>
                <PettIf condicional={!carregandoRegistro}>
                    <PettTab activeIndex={aba} onTabChange={setAba}>
                        <PettTabPanel header="Geral">
                            <div className="row g-1 mb-1">
                                <PettFieldText size="col-lg-2 col-md-2 col-sm-4" label="CÓDIGO" name="TUR_CODIGO" value={turma.TUR_CODIGO} readOnly disabled/>
                                <PettFieldText size="col-lg-2 col-md-2 col-sm-4" label="DATA CADASTRO" name="TUR_DTCADASTRO" value={formatarDataStr(turma.TUR_DTCADASTRO)} readOnly disabled/>
                                <PettFieldDrop size="col-lg-2 col-md-2 col-sm-4" label="STATUS" name="TUR_STATUS" value={turma.TUR_STATUS} options={selectStatusTurma} readOnly disabled/>
                                <PettFieldText size="col-lg-2 col-md-2 col-sm-4" label="ANO" name="TUR_ANO" value={turma.TUR_ANO} set={setTurma} keyfilter="int" length="4" readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldText size="col-lg-2 col-md-2 col-sm-4" label="PERÍODO" name="TUR_PERIODO" value={turma.TUR_PERIODO} set={setTurma} keyfilter="int" readOnly={disableFields} disabled={disableFields}/>
                            </div>
                            <div className="row g-1 mb-1">
                                <PettFieldText size="col-lg-8 col-md-10 col-sm-12" label="DESCRIÇÃO" name="TUR_DESCRICAO" value={turma.TUR_DESCRICAO} set={setTurma} upper readOnly={disableFields} disabled={disableFields}/>
                            </div>
                            <div className="row g-1 mb-1">
                                <PettFieldLoc size="col-lg-2 col-md-4 col-sm-4" label="CURSO" name="TUR_CURSO" value={turma.TUR_CURSO} set={setTurma} keyfilter="int" onClick={() => setShowCursosLoc(true)} onBlur={(e) => localizar(CURSOS, e.target.value, setTurma, mapaCursos)} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldText size="col-lg-6 col-md-7 col-sm-8" label="DESCRIÇÃO CURSO" name="CUR_DESCRICAO" value={turma.CUR_DESCRICAO} readOnly disabled/>
                            </div>
                            <div className="row g-1 mb-1">
                                <PettFieldLoc size="col-lg-2 col-md-4 col-sm-4" label="PROFESSOR" name="TUR_PROFESSOR" value={turma.TUR_PROFESSOR} set={setTurma} keyfilter="int" onClick={() => setShowVendedoresLoc(true)} onBlur={(e) => localizar(VENDEDORES, e.target.value, setTurma, mapaVendedores)} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldText size="col-lg-6 col-md-7 col-sm-8" label="NOME PROFESSOR" name="VEN_NOME" value={turma.VEN_NOME} readOnly disabled/>
                            </div>
                            <div className="row g-1 mb-1">
                                <PettFieldDate size="col-lg-2 col-md-2 col-sm-6" label="DATA INÍCIO" name="TUR_DTINICIO" value={turma.TUR_DTINICIO} set={setTurma} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldText size="col-lg-2 col-md-2 col-sm-6" label="DATA TÉRMINO" name="TUR_DTTERMINO" value={formatarDataStr(turma.TUR_DTTERMINO)} readOnly disabled/>
                                <PettFieldText size="col-lg-2 col-md-2 col-sm-6" label="ENCONTROS" name="TUR_ENCONTROS" value={turma.TUR_ENCONTROS} set={setTurma} keyfilter="int" readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldMask size="col-lg-2 col-md-2 col-sm-6" label="HORA AULA" name="TUR_HORAAULA" mask="99:99" value={(turma.TUR_HORAAULA || '').slice(0, 5)} set={setTurma} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldText size="col-lg-2 col-md-2 col-sm-6" label="CARGA HORÁRIA" name="TUR_CARGAHORARIA" value={turma.TUR_CARGAHORARIA} readOnly disabled/>
                                <PettFieldFloat size="col-lg-2 col-md-2 col-sm-6" label="MÉDIA MÍNIMA" name="TUR_MEDIAMINIMA" value={turma.TUR_MEDIAMINIMA} set={setTurma} readOnly={disableFields} disabled={disableFields}/>
                            </div>
                            <div className="row g-1 mb-1">
                                <PettFieldText size="col-lg-2 col-md-4 col-sm-12" label="HORÁRIO" name="TUR_HORARIO" value={turma.TUR_HORARIO} set={setTurma} length="25" readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldText size="col-lg-2 col-md-4 col-sm-12" label="SALA" name="TUR_SALA" value={turma.TUR_SALA} set={setTurma} length="50" readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldDate size="col-lg-2 col-md-3 col-sm-6" label="FÉRIAS INÍCIO" name="TUR_FERIASINICIO" value={turma.TUR_FERIASINICIO} set={setTurma} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldDate size="col-lg-2 col-md-3 col-sm-6" label="FÉRIAS TÉRMINO" name="TUR_FERIASTERMINO" value={turma.TUR_FERIASTERMINO} set={setTurma} readOnly={disableFields} disabled={disableFields}/>
                            </div>
                            <h6 className="mt-3 mb-2">DIAS DA SEMANA E VEZES POR DIA</h6>
                            <div className="row g-1 mb-1 align-items-center">
                                <PettFieldText size="col-lg-1 col-md-2 col-sm-6" label="VEZES" name="TUR_DOMINGOVEZES" value={turma.TUR_DOMINGOVEZES} set={setTurma} keyfilter="int" readOnly={disableFields || turma.TUR_DOMINGO!=='S'} disabled={disableFields || turma.TUR_DOMINGO!=='S'}/>
                                <PettSwitch size="col-lg-2 col-md-3 col-sm-6" label="DOMINGO" name="TUR_DOMINGO" value={turma.TUR_DOMINGO} set={setTurma} readOnly={disableFields} disabled={disableFields}/>
                            </div>
                            <div className="row g-1 mb-1 align-items-center">
                                <PettFieldText size="col-lg-1 col-md-2 col-sm-6" label="VEZES" name="TUR_SEGUNDAVEZES" value={turma.TUR_SEGUNDAVEZES} set={setTurma} keyfilter="int" readOnly={disableFields || turma.TUR_SEGUNDA!=='S'} disabled={disableFields || turma.TUR_SEGUNDA!=='S'}/>
                                <PettSwitch size="col-lg-2 col-md-3 col-sm-6" label="SEGUNDA-FEIRA" name="TUR_SEGUNDA" value={turma.TUR_SEGUNDA} set={setTurma} readOnly={disableFields} disabled={disableFields}/>
                            </div>
                            <div className="row g-1 mb-1 align-items-center">
                                <PettFieldText size="col-lg-1 col-md-2 col-sm-6" label="VEZES" name="TUR_TERCAVEZES" value={turma.TUR_TERCAVEZES} set={setTurma} keyfilter="int" readOnly={disableFields || turma.TUR_TERCA!=='S'} disabled={disableFields || turma.TUR_TERCA!=='S'}/>
                                <PettSwitch size="col-lg-2 col-md-3 col-sm-6" label="TERÇA-FEIRA" name="TUR_TERCA" value={turma.TUR_TERCA} set={setTurma} readOnly={disableFields} disabled={disableFields}/>
                            </div>
                            <div className="row g-1 mb-1 align-items-center">
                                <PettFieldText size="col-lg-1 col-md-2 col-sm-6" label="VEZES" name="TUR_QUARTAVEZES" value={turma.TUR_QUARTAVEZES} set={setTurma} keyfilter="int" readOnly={disableFields || turma.TUR_QUARTA!=='S'} disabled={disableFields || turma.TUR_QUARTA!=='S'}/>
                                <PettSwitch size="col-lg-2 col-md-3 col-sm-6" label="QUARTA-FEIRA" name="TUR_QUARTA" value={turma.TUR_QUARTA} set={setTurma} readOnly={disableFields} disabled={disableFields}/>
                            </div>
                            <div className="row g-1 mb-1 align-items-center">
                                <PettFieldText size="col-lg-1 col-md-2 col-sm-6" label="VEZES" name="TUR_QUINTAVEZES" value={turma.TUR_QUINTAVEZES} set={setTurma} keyfilter="int" readOnly={disableFields || turma.TUR_QUINTA!=='S'} disabled={disableFields || turma.TUR_QUINTA!=='S'}/>
                                <PettSwitch size="col-lg-2 col-md-3 col-sm-6" label="QUINTA-FEIRA" name="TUR_QUINTA" value={turma.TUR_QUINTA} set={setTurma} readOnly={disableFields} disabled={disableFields}/>
                            </div>
                            <div className="row g-1 mb-1 align-items-center">
                                <PettFieldText size="col-lg-1 col-md-2 col-sm-6" label="VEZES" name="TUR_SEXTAVEZES" value={turma.TUR_SEXTAVEZES} set={setTurma} keyfilter="int" readOnly={disableFields || turma.TUR_SEXTA!=='S'} disabled={disableFields || turma.TUR_SEXTA!=='S'}/>
                                <PettSwitch size="col-lg-2 col-md-3 col-sm-6" label="SEXTA-FEIRA" name="TUR_SEXTA" value={turma.TUR_SEXTA} set={setTurma} readOnly={disableFields} disabled={disableFields}/>
                            </div>
                            <div className="row g-1 mb-1 align-items-center">
                                <PettFieldText size="col-lg-1 col-md-2 col-sm-6" label="VEZES" name="TUR_SABADOVEZES" value={turma.TUR_SABADOVEZES} set={setTurma} keyfilter="int" readOnly={disableFields || turma.TUR_SABADO!=='S'} disabled={disableFields || turma.TUR_SABADO!=='S'}/>
                                <PettSwitch size="col-lg-2 col-md-3 col-sm-6" label="SÁBADO" name="TUR_SABADO" value={turma.TUR_SABADO} set={setTurma} readOnly={disableFields} disabled={disableFields}/>
                            </div>
                        </PettTabPanel>

                        <PettTabPanel header={`Calendário (${calendario.length})`} disabled={operacao!=="visualizar"}>
                            <div className="box shadow-sm mb-2 align-items-center">
                                <PettButton caption="Gerar Calendário" icone="plus"      click={gerarCalendario}        disabled={!aberta}/>
                                <PettButton caption="Inserir Data"     icone="plus"      click={() => abrirData(null)}  disabled={!aberta || calendario.length===0}/>
                                <PettButton caption="Ajustar Chamada"  icone="checkmark" click={ajustarChamada}         disabled={calendario.length===0}/>
                                <span className="ms-2">{turma.QTDEALUNOS ?? 0} matrícula(s) na turma</span>
                            </div>
                            <PettGrid className="mb-5" listagem={calendario} rowSelect={(item) => setChamada(item)} emptyMessage="Calendário não gerado.">
                                <PettColumn field="CAL_CONTADOR" header="Nº" sortable align="center" alignHeader="center"></PettColumn>
                                <PettColumn field="CAL_DATA" header="Data" body={(rowData) => formatarDataStr2(rowData,'CAL_DATA')} sortable align="center" alignHeader="center"></PettColumn>
                                <PettColumn field="CAL_DATA" header="Dia" body={textoDiaSemana}></PettColumn>
                                <PettColumn field="CAL_TIPO" header="Tipo" sortable></PettColumn>
                                <PettColumn field="CAL_STATUSCHAMADA" header="Chamada" body={textoChamada} sortable align="center" alignHeader="center"></PettColumn>
                                <PettColumn field="ALUNOS" header="Alunos" sortable align="right" alignHeader="right"></PettColumn>
                                <PettColumn field="PRESENTES" header="Presentes" sortable align="right" alignHeader="right"></PettColumn>
                                <PettColumn field="CONTEUDOS" header="Conteúdos" sortable align="right" alignHeader="right"></PettColumn>
                                <PettColumn header="" body={opcoesRegistro} align="center"></PettColumn>
                            </PettGrid>
                        </PettTabPanel>

                        <PettTabPanel header="Observações">
                            <div className="row g-1 mb-1">
                                <PettFieldTextArea size="col-12" label="OBSERVAÇÕES" name="TUR_OBSERVACOES" value={turma.TUR_OBSERVACOES} set={setTurma} rows="10" readOnly={disableFields} disabled={disableFields}/>
                            </div>
                        </PettTabPanel>
                    </PettTab>
                </PettIf>
            </ColunaCentral>
        </PettIf>

        <PettIf condicional={operacao==="listar" || operacao===""}>
            <ColunaCentral left="false" right="false" className="container-fluid pt-3">
                <div className="row mb-2 g-1">
                    <PettFieldText size="col-lg-1 col-md-2 col-sm-12" label="CÓDIGO" name="TUR_CODIGO" value={pesquisa.TUR_CODIGO} set={setPesquisa} keyfilter="int"/>
                    <PettFieldText size="col-lg-4 col-md-4 col-sm-12" label="DESCRIÇÃO" name="TUR_DESCRICAO" value={pesquisa.TUR_DESCRICAO} set={setPesquisa}/>
                    <PettFieldText size="col-lg-3 col-md-4 col-sm-12" label="PROFESSOR" name="VEN_NOME" value={pesquisa.VEN_NOME} set={setPesquisa}/>
                    <PettFieldDrop size="col-lg-2 col-md-2 col-sm-12" label="STATUS" name="TUR_STATUS" value={pesquisa.TUR_STATUS} set={setPesquisa} options={statusPesquisa}/>
                </div>

                <div className="box shadow-sm">
                    <PettButton caption="Pesquisar" icone="search" click={hPesquisar} />
                    <PettButton caption="Limpar" icone="reset" click={reset} />
                </div>

                <PettGrid className="my-4" listagem={listagem} rowSelect={onRowSelect}>
                    <PettColumn field="TUR_CODIGO" header="Código" sortable></PettColumn>
                    <PettColumn field="TUR_DESCRICAO" header="Descrição" sortable></PettColumn>
                    <PettColumn field="CUR_DESCRICAO" header="Curso" sortable></PettColumn>
                    <PettColumn field="VEN_NOME" header="Professor" sortable></PettColumn>
                    <PettColumn field="TUR_ANO" header="Ano" sortable align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="TUR_DTINICIO" header="Início" body={(rowData) => formatarDataStr2(rowData,'TUR_DTINICIO')} sortable align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="TUR_DTTERMINO" header="Término" body={(rowData) => formatarDataStr2(rowData,'TUR_DTTERMINO')} sortable align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="TUR_STATUS" header="Status" body={textoStatus} sortable align="center" alignHeader="center"></PettColumn>
                </PettGrid>
                <Sentinela onIntersect={() => carregarMais(operacao, pesquisa)} carregando={carregando} final={final} length={listagem.length} erro={erro} />
            </ColunaCentral>
        </PettIf>
        <Rodape />

        <CursosLoc showModal={showCursosLoc} onCloseModal={(data) => { selecionar(data, setTurma, mapaCursos); setShowCursosLoc(false); }}/>
        <VendedoresLoc showModal={showVendedoresLoc} onCloseModal={(data) => { selecionar(data, setTurma, mapaVendedores); setShowVendedoresLoc(false); }}/>

        <PettModal show={showData} size="md" position="top" title={dataCal.CAL_CODIGO ? 'Alterar data do calendário' : 'Inserir data no calendário'} onHide={() => setShowData(false)}>
            <div className="row g-1 mb-1">
                <PettFieldDate size="col-6" label="DATA" name="CAL_DATA" value={dataCal.CAL_DATA} set={setDataCal}/>
                <PettFieldDrop size="col-6" label="TIPO" name="CAL_TIPO" value={dataCal.CAL_TIPO} set={setDataCal} options={selectTipoCalendario}/>
            </div>
            <PettModal.Footer>
                <PettButton caption="Salvar" icone="checkmark" click={salvarData} disabled={!dataCal.CAL_DATA}/>
                <PettButton caption="Cancelar" icone="cancel" click={() => setShowData(false)}/>
            </PettModal.Footer>
        </PettModal>

        <PettIf condicional={showAlunos}>
            <TurmasAlunos showModal={showAlunos} turma={turma.TUR_CODIGO} titulo={'Alunos da turma ' + turma.TUR_DESCRICAO}
                onCloseModal={(alterou) => { setShowAlunos(false); aposModal(alterou); }}/>
        </PettIf>
        <PettIf condicional={showRel}>
            <TurmasRel showModal={showRel} turma={operacao==="visualizar" ? turma.TUR_CODIGO : ''} onCloseModal={() => setShowRel(false)}/>
        </PettIf>
        <PettIf condicional={!!notas}>
            <TurmasNotas showModal={!!notas} turma={turma.TUR_CODIGO} tipo={notas}
                titulo={(notas==='avaliacao' ? 'Notas de avaliação - ' : 'Notas de exercício - ') + turma.TUR_DESCRICAO}
                onCloseModal={() => setNotas(null)}/>
        </PettIf>
        <PettModal show={!!resultados} size="lg" position="top" title="Gerar todos os calendários" onHide={() => setResultados(null)}>
            <p>{resultados?.aviso}</p>
            <PettGrid listagem={resultados?.lista ?? []} emptyMessage="Nenhuma turma aberta.">
                <PettColumn field="TUR_CODIGO" header="Turma" sortable></PettColumn>
                <PettColumn field="TUR_DESCRICAO" header="Descrição" sortable></PettColumn>
                <PettColumn field="OK" header="Situação" body={(r) => r.OK==='S' ? 'GERADO' : 'ERRO'} sortable align="center" alignHeader="center"></PettColumn>
                <PettColumn field="MENSAGEM" header="Mensagem"></PettColumn>
            </PettGrid>
            <PettModal.Footer>
                <PettButton caption="Fechar" icone="cancel" click={() => setResultados(null)}/>
            </PettModal.Footer>
        </PettModal>
        <PettIf condicional={!!chamada}>
            <Chamadas showModal={!!chamada} calendario={chamada?.CAL_CODIGO} turma={turma.TUR_CODIGO}
                onCloseModal={(alterou) => { setChamada(null); aposModal(alterou); }}/>
        </PettIf>
        <PettIf condicional={!!conteudos}>
            <Conteudos showModal={!!conteudos} calendario={conteudos?.CAL_CODIGO}
                titulo={conteudos ? `Conteúdos - Encontro ${conteudos.CAL_CONTADOR} - ${formatarDataStr(conteudos.CAL_DATA)}` : ''}
                onCloseModal={(alterou) => { setConteudos(null); aposModal(alterou); }}/>
        </PettIf>
    </>
}

export default Turmas;
