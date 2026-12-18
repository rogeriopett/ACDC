//Atualizacoes:
//2026.12.18 - Criada a partir do FormSeguros do Firenet (rota firenet/seguros do Phill, modulo Corretora): cadastro, finalizar,
//             cancelar, inutilizar, inserir endosso, registro original, gerar e editar parcelas (FormSegurosParcelas), baixar
//             parcelas (SegurosParcelasBaixar), anexos (SegurosAnexos) e relatorios (SegurosRel).
import { useContext, useEffect, useState } from 'react';
import { useNavigate, useParams } from 'react-router-dom';

import { PettBadge } from 'pett-componentes';
import { PettButton } from 'pett-componentes';
import { PettColumn } from 'pett-componentes';
import { PettFieldDate } from 'pett-componentes';
import { PettFieldDrop } from 'pett-componentes';
import { PettFieldLoc } from 'pett-componentes';
import { PettFieldMoney } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettFieldTextArea } from 'pett-componentes';
import { PettGrid } from 'pett-componentes';
import { PettIf } from 'pett-componentes';
import { PettMensagem } from 'pett-componentes';
import { PettModal } from 'pett-componentes';
import { PettTab } from 'pett-componentes';
import { PettTabPanel } from 'pett-componentes';

import Api from '../../Api';
import { AuthContext } from '../../Contextos/Auth';
import { useListagem } from '../../Hooks/useListagem';
import { usePesquisaSalva } from '../../Hooks/usePesquisaSalva';
import { useLocalizar, CLIENTES, CONDICOES, FORNECEDORES, SEGUROSTIPOS, VENDEDORES } from '../../Hooks/useLocalizar';
import { useTabela } from '../../Hooks/useTabela';
import AtualizadoPor from '../../Componentes/AtualizadoPor';
import BarraOpcoes from '../../Componentes/BarraOpcoes';
import BarraSuperior from '../../Componentes/BarraSuperior';
import ClientesLoc from '../../Componentes/Localizadores/ClientesLoc';
import ColunaCentral from '../../Componentes/ColunaCentral';
import CondicoesLoc from '../../Componentes/Localizadores/CondicoesLoc';
import FornecedoresLoc from '../../Componentes/Localizadores/FornecedoresLoc';
import Loading from '../../Componentes/Loading';
import Rodape from '../../Componentes/Rodape';
import SegurosAnexos from './SegurosAnexos';
import SegurosParcelasBaixar from './SegurosParcelasBaixar';
import SegurosRel from './SegurosRel';
import SegurosTiposLoc from '../../Componentes/Localizadores/SegurosTiposLoc';
import Sentinela from '../../Componentes/Sentinela';
import VendedoresLoc from '../../Componentes/Localizadores/VendedoresLoc';
import { selectDiaPreferencial, selectOrigemSeguro, selectStatusSeguro, selectStatusTurma } from '../../Combox';
import { formatarDataFb, formatarDataStr, formatarDataStr2, formatarMoeda, tratarCatch } from '../../Funcoes';

const mapaClientes     = { SEG_CLIENTE: 'CLI_CODIGO', CLI_NOME: 'CLI_NOME' };
const mapaSeguradoras  = { SEG_SEGURADORA: 'FOR_CODIGO', FOR_NOME: 'FOR_NOME' };
const mapaTipos        = { SEG_SEGUROTIPO: 'SGT_CODIGO', SGT_DESCRICAO: 'SGT_DESCRICAO' };
// como o DBEdit5Exit do Firenet, o vendedor traz a comissao dele.
const mapaVendedores   = { SEG_VENDEDOR: 'VEN_CODIGO', VEN_NOME: 'VEN_NOME', SEG_COMISSAOVENDEDOR: 'VEN_COMISSAO' };
const mapaCondicoes    = { SEG_CONDICAO: 'CPG_CODIGO', CPG_DESCRICAO: 'CPG_DESCRICAO' };

const statusPesquisa = [{ value: '', label: 'TODOS' }, ...selectStatusSeguro];

// cor do badge de cada status.
const coresStatus = { P: 'orange', A: 'green', C: 'red', I: 'neutral' };

// status da parcela: A aberta, B baixada (as mesmas opcoes das turmas).
const selectStatusParcela = selectStatusTurma;

const pesquisaVazia = { SEG_CODIGO: '', CLI_NOME: '', FOR_NOME: '', SEG_PROPOSTA: '', SEG_APOLICE: '', SEG_STATUS: '', DATAINICIAL: '', DATAFINAL: '' };

// padroes do AfterInsert da TBSeguros do Firenet (vendedor, comissao dele, condicao e datas vem da op parametros).
const vazio = {
    SEG_CODIGO: '',
    SEG_DTCADASTRO: '',
    SEG_STATUS: 'P',
    SEG_CLIENTE: '',
    CLI_NOME: '',
    SEG_SEGURADORA: '',
    FOR_NOME: '',
    SEG_SEGUROTIPO: '',
    SGT_DESCRICAO: '',
    SEG_VENDEDOR: '',
    VEN_NOME: '',
    SEG_CONDICAO: '',
    CPG_DESCRICAO: '',
    SEG_PROPOSTA: '',
    SEG_APOLICE: '',
    SEG_ENDOSSO: '',
    SEG_ORIGINAL: '',
    SEG_ORIGEM: 'N',
    SEG_DTEMISSAO: '',
    SEG_DTINICIO: '',
    SEG_DTTERMINO: '',
    SEG_DTLEMBRETE: '',
    SEG_DTCANCELAMENTO: '',
    SEG_DIAPREFERENCIAL: '0',
    SEG_VALORPREMIO: 0,
    SEG_VALORADICIONAL: 0,
    SEG_VALORFRANQUIA: 0,
    SEG_VALORIOFPORC: 0,
    SEG_VALORIOF: 0,
    SEG_VALORTOTAL: 0,
    SEG_COMISSAO: 0,
    SEG_COMISSAOVENDEDOR: 0,
    SEG_VALORCOMISSAO: 0,
    SEG_VALORCOMISSAOVENDEDOR: 0,
    SEG_DESCRICAOAPOLICE: '',
    SEG_DESCRICAOCANCELAMENTO: '',
    SEG_DESCRICAOPERDA: '',
    PARCELAS: [],
    ENDOSSOS: [],
};

// Campos enviados ao salvar (status, cancelamento, endosso e registro original tem rotinas proprias; os valores calculados o Phill refaz).
const transformarDados = (dados) => ({
    SEG_CODIGO: dados.SEG_CODIGO || '',
    SEG_CLIENTE: dados.SEG_CLIENTE || '',
    SEG_SEGURADORA: dados.SEG_SEGURADORA || '',
    SEG_SEGUROTIPO: dados.SEG_SEGUROTIPO || '',
    SEG_VENDEDOR: dados.SEG_VENDEDOR || '',
    SEG_CONDICAO: dados.SEG_CONDICAO || '',
    SEG_PROPOSTA: dados.SEG_PROPOSTA || '',
    SEG_APOLICE: dados.SEG_APOLICE || '',
    SEG_ORIGEM: dados.SEG_ORIGEM || 'N',
    SEG_DTEMISSAO: formatarDataFb(dados.SEG_DTEMISSAO),
    SEG_DTINICIO: formatarDataFb(dados.SEG_DTINICIO),
    SEG_DTTERMINO: formatarDataFb(dados.SEG_DTTERMINO),
    SEG_DTLEMBRETE: formatarDataFb(dados.SEG_DTLEMBRETE),
    SEG_DIAPREFERENCIAL: dados.SEG_DIAPREFERENCIAL ?? '0',
    SEG_VALORPREMIO: dados.SEG_VALORPREMIO ?? 0,
    SEG_VALORADICIONAL: dados.SEG_VALORADICIONAL ?? 0,
    SEG_VALORFRANQUIA: dados.SEG_VALORFRANQUIA ?? 0,
    SEG_VALORIOFPORC: dados.SEG_VALORIOFPORC ?? 0,
    SEG_COMISSAO: dados.SEG_COMISSAO ?? 0,
    SEG_COMISSAOVENDEDOR: dados.SEG_COMISSAOVENDEDOR ?? 0,
    SEG_DESCRICAOAPOLICE: dados.SEG_DESCRICAOAPOLICE || '',
    SEG_DESCRICAOCANCELAMENTO: dados.SEG_DESCRICAOCANCELAMENTO || '',
    SEG_DESCRICAOPERDA: dados.SEG_DESCRICAOPERDA || '',
});

const textoStatus = (status) => selectStatusSeguro.find((s) => s.value===status)?.label ?? status;

const badgeStatus = (rowData) => (
    <PettBadge variant={coresStatus[rowData.SEG_STATUS] ?? 'neutral'} contador={false}>
        {textoStatus(rowData.SEG_STATUS)}
    </PettBadge>
);

const numero = (valor) => Number(valor) || 0;
const arredondar = (valor) => Math.round((valor + Number.EPSILON) * 100) / 100;

// IncMonth do Delphi: soma os meses e, se o dia nao existe no mes, fica no ultimo dia.
function somarMeses(data, meses) {
    const iso = formatarDataFb(data);
    if (!iso) return '';
    const [ano, mes, dia] = iso.split('-').map(Number);
    const alvo = new Date(ano, mes - 1 + meses, 1);
    const ultimo = new Date(alvo.getFullYear(), alvo.getMonth() + 1, 0).getDate();
    alvo.setDate(Math.min(dia, ultimo));
    return formatarDataFb(alvo);
}

function Seguros() {
    const { id } = useParams();
    const navigate = useNavigate();
    const { logout, empresaSelecionada } = useContext(AuthContext);
    const { localizar, selecionar } = useLocalizar();
    const { listagem, setListagem, carregando, carregarMais, final, listar, erro } = useListagem('firenet/seguros', 'Seguros listar', logout);
    const { pesquisa, setPesquisa, carregarPesquisa, gravarPesquisa } = usePesquisaSalva('Seguros', pesquisaVazia);
    const [ showClientesLoc, setShowClientesLoc ] = useState(false);
    const [ showSeguradorasLoc, setShowSeguradorasLoc ] = useState(false);
    const [ showTiposLoc, setShowTiposLoc ] = useState(false);
    const [ showVendedoresLoc, setShowVendedoresLoc ] = useState(false);
    const [ showCondicoesLoc, setShowCondicoesLoc ] = useState(false);
    const [ showCancelar, setShowCancelar ] = useState(false);
    const [ cancelamento, setCancelamento ] = useState({ DTCANCELAMENTO: '', MOTIVO: '' });
    const [ showEndosso, setShowEndosso ] = useState(false);
    const [ endosso, setEndosso ] = useState({ NUMERO: '' });
    const [ parcela, setParcela ] = useState(null);
    const [ showBaixar, setShowBaixar ] = useState(false);
    const [ showAnexos, setShowAnexos ] = useState(false);
    const [ showRel, setShowRel ] = useState(false);

    const {
        cancelarEdicao,
        cancelarInsercao,
        carregandoRegistro,
        disableFields,
        editar,
        excluir,
        inserir,
        operacao,
        registro: seguro,
        salvar,
        setOperacao,
        setRegistro: setSeguro,
        visualizar,
    } = useTabela('firenet/seguros', vazio, 'SEG_CODIGO', 'CLI_NOME', transformarDados);

    const status = seguro.SEG_STATUS;
    const original = numero(seguro.SEG_ORIGINAL);

    // valores calculados como no TBSegurosBeforePost do Firenet (o Phill refaz ao gravar).
    const premio = numero(seguro.SEG_VALORPREMIO);
    const adicional = numero(seguro.SEG_VALORADICIONAL);
    const valorIof = arredondar(premio / 100 * numero(seguro.SEG_VALORIOFPORC));
    const valorTotal = arredondar(premio + adicional + valorIof);
    const valorComissao = arredondar((premio + adicional) / 100 * numero(seguro.SEG_COMISSAO));
    const valorComissaoVendedor = arredondar(valorComissao / 100 * numero(seguro.SEG_COMISSAOVENDEDOR));

    // Handlers que chamam os métodos do Hook passando contexto local
    const hSalvar    = () => salvar(listagem, setListagem);
    const hExcluir   = () => excluir(seguro, () => listar(pesquisa, true));
    const hEditar    = () => editar(seguro);
    const hListagem  = () => setOperacao('listar');
    const hPesquisar = () => { setOperacao('listar'); gravarPesquisa(pesquisa); listar(pesquisa, true); }

    // /seguros/:id abre o seguro direto.
    useEffect(() => {
        if (Number(id) > 0) visualizar(id);
        else listar(carregarPesquisa(), true);
        //eslint-disable-next-line
    },[id]);

    function reset() {
        setPesquisa(pesquisaVazia);
        gravarPesquisa(pesquisaVazia);
        listar(pesquisaVazia, true);
    };

    const onRowSelect = (event) => {
        visualizar(event.SEG_CODIGO);
    };

    function dadosBase(op, campos = {}) {
        const formData = new FormData();
        formData.set('op', op);
        formData.set('empresa', empresaSelecionada.value);
        Object.keys(campos).forEach((key) => formData.set(key, campos[key] ?? ''));
        return formData;
    }

    // Novo: padroes da op parametros (vendedor do usuario com a comissao, condicao padrao e datas).
    async function hNovo() {
        try {
            const response = await Api.post('firenet/seguros', dadosBase('parametros'));
            if (response.data.erro === 'S') throw response;
            inserir(response.data.msg ?? {});
        } catch (error) {
            tratarCatch('Seguros parametros', error, logout);
            inserir();
        }
    }

    // ops que devolvem o seguro (o original ou o endosso gerado); o aviso aparece numa mensagem.
    async function executar(op, campos = {}) {
        try {
            PettMensagem.carregando('Processando...', 'Aguarde...');
            const response = await Api.post('firenet/seguros', dadosBase(op, { SEG_CODIGO: seguro.SEG_CODIGO, ...campos }));
            PettMensagem.fechar();
            if (response.data.erro === 'S') throw response;
            const novo = response.data.msg;
            setSeguro(novo);
            if (String(novo.SEG_CODIGO) === String(seguro.SEG_CODIGO))
                setListagem(prev => prev.map(item => item.SEG_CODIGO === novo.SEG_CODIGO ? { ...item, ...novo } : item));
            else
                listar(pesquisa, true);
            if (response.data.aviso) PettMensagem.sucesso('Seguro', response.data.aviso);
            return true;
        } catch (error) {
            PettMensagem.fechar();
            tratarCatch('Seguros '+op, error, logout);
            return false;
        }
    }

    async function confirmar(op, titulo, texto) {
        if (await PettMensagem.confirmar(titulo, texto)) executar(op);
    }

    // DBEdit16Exit do Firenet: o inicio leva o termino para 12 meses depois e o lembrete para 11.
    const setInicio = (acao) => setSeguro((prev) => {
        const novo = typeof acao === 'function' ? acao(prev) : acao;
        if (novo.SEG_DTINICIO && novo.SEG_DTINICIO !== prev.SEG_DTINICIO)
            return { ...novo, SEG_DTTERMINO: somarMeses(novo.SEG_DTINICIO, 12), SEG_DTLEMBRETE: somarMeses(novo.SEG_DTINICIO, 11) };
        return novo;
    });

    function abrirCancelar() {
        setCancelamento({ DTCANCELAMENTO: formatarDataFb(new Date()), MOTIVO: '' });
        setShowCancelar(true);
    }

    async function efetuarCancelamento() {
        if ((cancelamento.MOTIVO ?? '').trim().length < 15) { PettMensagem.aviso('Cancelar apólice', 'Digite o motivo do cancelamento (mínimo 15 caracteres).'); return; }
        if (await executar('cancelar', { DTCANCELAMENTO: formatarDataFb(cancelamento.DTCANCELAMENTO), MOTIVO: cancelamento.MOTIVO })) setShowCancelar(false);
    }

    function abrirEndosso() {
        setEndosso({ NUMERO: '' });
        setShowEndosso(true);
    }

    async function gerarEndosso() {
        if ((endosso.NUMERO ?? '').trim().length < 3) { PettMensagem.aviso('Inserir endosso', 'Digite o número do endosso (mínimo 3 caracteres).'); return; }
        if (await executar('endosso', { NUMERO: endosso.NUMERO })) setShowEndosso(false);
    }

    async function gerarParcelas() {
        const texto = (seguro.PARCELAS ?? []).length > 0
            ? 'As parcelas atuais serão eliminadas e geradas novamente pela condição de pagamento. Continuar?'
            : 'Gerar as parcelas pela condição de pagamento?';
        if (await PettMensagem.confirmar('Gerar parcelas', texto)) executar('gerarparcelas');
    }

    // FormSegurosParcelas: clique na parcela.
    function abrirParcela(item) {
        if (operacao !== 'visualizar') return;
        setParcela({ ...item });
    }

    async function salvarParcela() {
        if (await executar('parcela', {
            SGP_CODIGO: parcela.SGP_CODIGO,
            SGP_DTVENCIMENTO: formatarDataFb(parcela.SGP_DTVENCIMENTO),
            SGP_DTPAGAMENTO: formatarDataFb(parcela.SGP_DTPAGAMENTO),
            SGP_DTRECEBIMENTO: formatarDataFb(parcela.SGP_DTRECEBIMENTO),
            SGP_VALOR: parcela.SGP_VALOR ?? 0,
            SGP_STATUS: parcela.SGP_STATUS,
        })) setParcela(null);
    }

    const abrirSeguro = (codigo) => navigate('/seguros/' + codigo);

    return <>
        <BarraSuperior />
        <BarraOpcoes titulo="Cadastro de Seguros" linkBack="/">
            <PettButton caption="Localizar"  icone="search"    click={hListagem}        condicional={operacao==="visualizar"}/>
            <PettButton caption="Novo"       icone="plus"      click={hNovo}            condicional={operacao==="visualizar" || operacao==="listar" || operacao===""}/>
            <PettButton caption="Excluir"    icone="minus"     click={hExcluir}         condicional={operacao==="visualizar"}/>
            <PettButton caption="Editar"     icone="pencil"    click={hEditar}          condicional={operacao==="visualizar"}/>
            <PettButton caption="Opções"     icone="opened_folder" condicional={operacao==="visualizar"} menu={[
                { rotulo: 'Finalizar proposta', disabled: status!=='P', onClick: () => confirmar('finalizar', 'Finalizar proposta', 'Finalizar a proposta? Ela passa a ser uma apólice.') },
                { rotulo: 'Cancelar apólice', disabled: status!=='A', onClick: abrirCancelar },
                { rotulo: 'Inutilizar proposta', disabled: status!=='P', onClick: () => confirmar('inutilizar', 'Inutilizar proposta', 'Inutilizar a proposta?') },
                { divisor: true },
                { rotulo: 'Inserir endosso', disabled: status!=='A' || original > 0, onClick: abrirEndosso },
                { rotulo: 'Abrir registro original', disabled: original === 0, onClick: () => abrirSeguro(original) },
                { divisor: true },
                { rotulo: 'Gerar parcelas', onClick: gerarParcelas },
                { rotulo: 'Anexos', onClick: () => setShowAnexos(true) },
            ]}/>
            <PettButton caption="Baixar Parcelas" icone="checkmark" click={() => setShowBaixar(true)} condicional={operacao==="visualizar" || operacao==="listar" || operacao===""}/>
            <PettButton caption="Relatórios" icone="print"     click={() => setShowRel(true)} condicional={operacao==="visualizar" || operacao==="listar" || operacao===""}/>
            <PettButton caption="Salvar"     icone="checkmark" click={hSalvar}         condicional={operacao==="inserir" || operacao==="atualizar"}/>
            <PettButton caption="Cancelar"   icone="cancel"    click={cancelarInsercao} condicional={operacao==="inserir"}/>
            <PettButton caption="Cancelar"   icone="cancel"    click={cancelarEdicao}   condicional={operacao==="atualizar"}/>
            <AtualizadoPor usuario={seguro.SEG_USUARIO} data={seguro.SEG_DTATUALIZACAO} hora={seguro.SEG_HRATUALIZACAO} condicional={operacao==="visualizar"}/>
        </BarraOpcoes>

        <PettIf condicional={operacao==="inserir" || operacao==="atualizar" || operacao==="visualizar"}>
            <ColunaCentral left="false" right="false" className="container-fluid pt-3">
                <Loading status={carregandoRegistro}/>
                <PettIf condicional={!carregandoRegistro}>
                    <div className="row g-1 mb-1">
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-4" label="CÓDIGO" name="SEG_CODIGO" value={seguro.SEG_CODIGO} readOnly disabled/>
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-4" label="DATA CADASTRO" name="SEG_DTCADASTRO" value={formatarDataStr(seguro.SEG_DTCADASTRO)} readOnly disabled/>
                        <PettFieldDrop size="col-lg-2 col-md-3 col-sm-4" label="STATUS" name="SEG_STATUS" value={seguro.SEG_STATUS} options={selectStatusSeguro} readOnly disabled/>
                        <PettFieldDrop size="col-lg-2 col-md-3 col-sm-4" label="ORIGEM" name="SEG_ORIGEM" value={seguro.SEG_ORIGEM} set={setSeguro} options={selectOrigemSeguro} readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-4" label="REGISTRO ORIGINAL" name="SEG_ORIGINAL" value={original > 0 ? seguro.SEG_ORIGINAL : ''} readOnly disabled/>
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-4" label="ENDOSSO" name="SEG_ENDOSSO" value={seguro.SEG_ENDOSSO} readOnly disabled/>
                    </div>
                    <div className="row g-1 mb-1">
                        <PettFieldLoc size="col-lg-2 col-md-3 col-sm-4" label="CLIENTE" name="SEG_CLIENTE" value={seguro.SEG_CLIENTE} set={setSeguro} keyfilter="int" onClick={() => setShowClientesLoc(true)} onBlur={(e) => localizar(CLIENTES, e.target.value, setSeguro, mapaClientes)} readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldText size="col-lg-4 col-md-9 col-sm-8" label="NOME CLIENTE" name="CLI_NOME" value={seguro.CLI_NOME} readOnly disabled/>
                        <PettFieldLoc size="col-lg-2 col-md-3 col-sm-4" label="SEGURADORA" name="SEG_SEGURADORA" value={seguro.SEG_SEGURADORA} set={setSeguro} keyfilter="int" onClick={() => setShowSeguradorasLoc(true)} onBlur={(e) => localizar(FORNECEDORES, e.target.value, setSeguro, mapaSeguradoras)} readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldText size="col-lg-4 col-md-9 col-sm-8" label="NOME SEGURADORA" name="FOR_NOME" value={seguro.FOR_NOME} readOnly disabled/>
                    </div>
                    <div className="row g-1 mb-1">
                        <PettFieldLoc size="col-lg-2 col-md-3 col-sm-4" label="TIPO SEGURO" name="SEG_SEGUROTIPO" value={seguro.SEG_SEGUROTIPO} set={setSeguro} keyfilter="int" onClick={() => setShowTiposLoc(true)} onBlur={(e) => localizar(SEGUROSTIPOS, e.target.value, setSeguro, mapaTipos)} readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldText size="col-lg-4 col-md-9 col-sm-8" label="DESCRIÇÃO TIPO" name="SGT_DESCRICAO" value={seguro.SGT_DESCRICAO} readOnly disabled/>
                        <PettFieldLoc size="col-lg-2 col-md-3 col-sm-4" label="VENDEDOR" name="SEG_VENDEDOR" value={seguro.SEG_VENDEDOR} set={setSeguro} keyfilter="int" onClick={() => setShowVendedoresLoc(true)} onBlur={(e) => localizar(VENDEDORES, e.target.value, setSeguro, mapaVendedores)} readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldText size="col-lg-4 col-md-9 col-sm-8" label="NOME VENDEDOR" name="VEN_NOME" value={seguro.VEN_NOME} readOnly disabled/>
                    </div>
                    <div className="row g-1 mb-1">
                        <PettFieldLoc size="col-lg-2 col-md-3 col-sm-4" label="CONDIÇÃO PAGTO" name="SEG_CONDICAO" value={seguro.SEG_CONDICAO} set={setSeguro} keyfilter="int" onClick={() => setShowCondicoesLoc(true)} onBlur={(e) => localizar(CONDICOES, e.target.value, setSeguro, mapaCondicoes)} readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldText size="col-lg-4 col-md-9 col-sm-8" label="DESCRIÇÃO CONDIÇÃO" name="CPG_DESCRICAO" value={seguro.CPG_DESCRICAO} readOnly disabled/>
                        <PettFieldDrop size="col-lg-2 col-md-3 col-sm-4" label="DIA VENCIMENTO" name="SEG_DIAPREFERENCIAL" value={String(seguro.SEG_DIAPREFERENCIAL ?? '0')} set={setSeguro} options={selectDiaPreferencial} readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-4" label="PROPOSTA" name="SEG_PROPOSTA" value={seguro.SEG_PROPOSTA} set={setSeguro} length="20" readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-4" label="APÓLICE" name="SEG_APOLICE" value={seguro.SEG_APOLICE} set={setSeguro} length="20" readOnly={disableFields} disabled={disableFields}/>
                    </div>
                    <div className="row g-1 mb-1">
                        <PettFieldDate size="col-lg-2 col-md-3 col-sm-4" label="EMISSÃO" name="SEG_DTEMISSAO" value={seguro.SEG_DTEMISSAO} set={setSeguro} readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldDate size="col-lg-2 col-md-3 col-sm-4" label="INÍCIO" name="SEG_DTINICIO" value={seguro.SEG_DTINICIO} set={setInicio} readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldDate size="col-lg-2 col-md-3 col-sm-4" label="TÉRMINO" name="SEG_DTTERMINO" value={seguro.SEG_DTTERMINO} set={setSeguro} readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldDate size="col-lg-2 col-md-3 col-sm-4" label="LEMBRETE" name="SEG_DTLEMBRETE" value={seguro.SEG_DTLEMBRETE} set={setSeguro} readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-4" label="CANCELAMENTO" name="SEG_DTCANCELAMENTO" value={formatarDataStr(seguro.SEG_DTCANCELAMENTO)} readOnly disabled/>
                    </div>
                    <div className="row g-1 mb-1">
                        <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="PRÊMIO" name="SEG_VALORPREMIO" value={seguro.SEG_VALORPREMIO} set={setSeguro} readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="ADICIONAL" name="SEG_VALORADICIONAL" value={seguro.SEG_VALORADICIONAL} set={setSeguro} readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="FRANQUIA" name="SEG_VALORFRANQUIA" value={seguro.SEG_VALORFRANQUIA} set={setSeguro} readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="IOF %" name="SEG_VALORIOFPORC" value={seguro.SEG_VALORIOFPORC} set={setSeguro} readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR IOF" name="SEG_VALORIOF" value={valorIof} readOnly disabled/>
                        <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR TOTAL" name="SEG_VALORTOTAL" value={valorTotal} readOnly disabled/>
                    </div>
                    <div className="row g-1 mb-1">
                        <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="COMISSÃO CORRETORA %" name="SEG_COMISSAO" value={seguro.SEG_COMISSAO} set={setSeguro} readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR COMISSÃO" name="SEG_VALORCOMISSAO" value={valorComissao} readOnly disabled/>
                        <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="COMISSÃO VENDEDOR %" name="SEG_COMISSAOVENDEDOR" value={seguro.SEG_COMISSAOVENDEDOR} set={setSeguro} readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR COM. VENDEDOR" name="SEG_VALORCOMISSAOVENDEDOR" value={valorComissaoVendedor} readOnly disabled/>
                    </div>

                    <PettTab className="mb-5 mt-3">
                        <PettTabPanel header="Descrição Apólice">
                            <div className="row g-1 mb-1">
                                <PettFieldTextArea size="col-12" label="DESCRIÇÃO DA APÓLICE" name="SEG_DESCRICAOAPOLICE" value={seguro.SEG_DESCRICAOAPOLICE} set={setSeguro} rows="8" readOnly={disableFields} disabled={disableFields}/>
                            </div>
                        </PettTabPanel>
                        <PettTabPanel header="Cancelamento">
                            <div className="row g-1 mb-1">
                                <PettFieldTextArea size="col-12" label="MOTIVO DO CANCELAMENTO" name="SEG_DESCRICAOCANCELAMENTO" value={seguro.SEG_DESCRICAOCANCELAMENTO} set={setSeguro} rows="8" readOnly={disableFields} disabled={disableFields}/>
                            </div>
                        </PettTabPanel>
                        <PettTabPanel header="Perda">
                            <div className="row g-1 mb-1">
                                <PettFieldTextArea size="col-12" label="DESCRIÇÃO DA PERDA" name="SEG_DESCRICAOPERDA" value={seguro.SEG_DESCRICAOPERDA} set={setSeguro} rows="8" readOnly={disableFields} disabled={disableFields}/>
                            </div>
                        </PettTabPanel>
                        <PettTabPanel header={(seguro.PARCELAS ?? []).length > 0 ? `Parcelas (${seguro.PARCELAS.length})` : 'Parcelas'}>
                            <PettIf condicional={operacao==="visualizar"}>
                                <div className="box shadow-sm mb-2">
                                    <PettButton caption="Gerar Parcelas" icone="refresh" click={gerarParcelas}/>
                                </div>
                            </PettIf>
                            <PettGrid listagem={seguro.PARCELAS ?? []} rowSelect={abrirParcela} emptyMessage="Nenhuma parcela. Use o Gerar Parcelas.">
                                <PettColumn field="SGP_PARCELA" header="Parcela" align="center" alignHeader="center"></PettColumn>
                                <PettColumn field="SGP_DTVENCIMENTO" header="Vencimento" body={(r) => formatarDataStr2(r,'SGP_DTVENCIMENTO')} align="center" alignHeader="center"></PettColumn>
                                <PettColumn field="SGP_DTPAGAMENTO" header="Pagamento" body={(r) => formatarDataStr2(r,'SGP_DTPAGAMENTO')} align="center" alignHeader="center"></PettColumn>
                                <PettColumn field="SGP_DTRECEBIMENTO" header="Recebimento" body={(r) => formatarDataStr2(r,'SGP_DTRECEBIMENTO')} align="center" alignHeader="center"></PettColumn>
                                <PettColumn field="SGP_VALOR" header="Valor" body={(r) => formatarMoeda(r,'SGP_VALOR')} align="right" alignHeader="right"></PettColumn>
                                <PettColumn field="SGP_COMISSAO" header="Com. Corretora" body={(r) => formatarMoeda(r,'SGP_COMISSAO')} align="right" alignHeader="right"></PettColumn>
                                <PettColumn field="SGP_COMISSAOVENDEDOR" header="Com. Vendedor" body={(r) => formatarMoeda(r,'SGP_COMISSAOVENDEDOR')} align="right" alignHeader="right"></PettColumn>
                                <PettColumn field="SGP_STATUS" header="Status" body={(r) => r.SGP_STATUS==='B' ? 'BAIXADA' : 'ABERTA'} align="center" alignHeader="center"></PettColumn>
                                <PettColumn field="SGP_DTATUALIZACAO" header="Dt. Atualização" body={(r) => formatarDataStr2(r,'SGP_DTATUALIZACAO')} align="center" alignHeader="center"></PettColumn>
                                <PettColumn field="SGP_USUARIO" header="Usuário"></PettColumn>
                            </PettGrid>
                        </PettTabPanel>
                        <PettTabPanel header={(seguro.ENDOSSOS ?? []).length > 0 ? `Endossos (${seguro.ENDOSSOS.length})` : 'Endossos'}>
                            <PettIf condicional={operacao==="visualizar" && status==='A' && original===0}>
                                <div className="box shadow-sm mb-2">
                                    <PettButton caption="Inserir Endosso" icone="plus" click={abrirEndosso}/>
                                </div>
                            </PettIf>
                            <PettGrid listagem={seguro.ENDOSSOS ?? []} rowSelect={(r) => abrirSeguro(r.SGE_ENDOSSO)} emptyMessage="Nenhum endosso.">
                                <PettColumn field="SGE_ENDOSSO" header="Código"></PettColumn>
                                <PettColumn field="SGE_NUMERO" header="Número do Endosso"></PettColumn>
                                <PettColumn field="SEG_DTEMISSAO" header="Emissão" body={(r) => formatarDataStr2(r,'SEG_DTEMISSAO')} align="center" alignHeader="center"></PettColumn>
                                <PettColumn field="SEG_STATUS" header="Status" body={badgeStatus} align="center" alignHeader="center"></PettColumn>
                            </PettGrid>
                        </PettTabPanel>
                    </PettTab>
                </PettIf>
            </ColunaCentral>
        </PettIf>

        <PettIf condicional={operacao==="listar" || operacao===""}>
            <ColunaCentral left="false" right="false" className="container-fluid pt-3">
                <div className="row g-1 mb-3">
                    <PettFieldDate size="col-lg-2 col-md-3 col-sm-6" label="EMISSÃO DE" name="DATAINICIAL" value={pesquisa.DATAINICIAL} set={setPesquisa}/>
                    <PettFieldDate size="col-lg-2 col-md-3 col-sm-6" label="ATÉ" name="DATAFINAL" value={pesquisa.DATAFINAL} set={setPesquisa}/>
                    <PettFieldText size="col-lg-1 col-md-2 col-sm-12" label="CÓDIGO" name="SEG_CODIGO" value={pesquisa.SEG_CODIGO} set={setPesquisa} keyfilter="int"/>
                    <PettFieldText size="col-lg-3 col-md-4 col-sm-12" label="CLIENTE" name="CLI_NOME" value={pesquisa.CLI_NOME} set={setPesquisa}/>
                    <PettFieldText size="col-lg-2 col-md-3 col-sm-12" label="SEGURADORA" name="FOR_NOME" value={pesquisa.FOR_NOME} set={setPesquisa}/>
                    <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="PROPOSTA" name="SEG_PROPOSTA" value={pesquisa.SEG_PROPOSTA} set={setPesquisa}/>
                    <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="APÓLICE" name="SEG_APOLICE" value={pesquisa.SEG_APOLICE} set={setPesquisa}/>
                    <PettFieldDrop size="col-lg-2 col-md-3 col-sm-12" label="STATUS" name="SEG_STATUS" value={pesquisa.SEG_STATUS} set={setPesquisa} options={statusPesquisa}/>
                </div>

                <div className="box shadow-sm">
                    <PettButton caption="Pesquisar" icone="search" click={hPesquisar} />
                    <PettButton caption="Limpar" icone="reset" click={reset} />
                </div>

                <PettGrid className="mt-4" listagem={listagem} rowSelect={onRowSelect}>
                    <PettColumn field="SEG_CODIGO" header="Código" sortable></PettColumn>
                    <PettColumn field="SEG_DTEMISSAO" header="Emissão" body={(rowData) => formatarDataStr2(rowData,'SEG_DTEMISSAO')} sortable align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="CLI_NOME" header="Cliente" sortable></PettColumn>
                    <PettColumn field="FOR_NOME" header="Seguradora" sortable></PettColumn>
                    <PettColumn field="SGT_DESCRICAO" header="Tipo" sortable></PettColumn>
                    <PettColumn field="SEG_PROPOSTA" header="Proposta" sortable></PettColumn>
                    <PettColumn field="SEG_APOLICE" header="Apólice" sortable></PettColumn>
                    <PettColumn field="SEG_VALORTOTAL" header="Total" body={(rowData) => formatarMoeda(rowData,'SEG_VALORTOTAL')} sortable align="right" alignHeader="right"></PettColumn>
                    <PettColumn field="SEG_STATUS" header="Status" body={badgeStatus} sortable align="center" alignHeader="center"></PettColumn>
                </PettGrid>
                <Sentinela onIntersect={() => carregarMais(operacao, pesquisa)} carregando={carregando} final={final} length={listagem.length} erro={erro} />
            </ColunaCentral>
        </PettIf>
        <Rodape />

        <ClientesLoc showModal={showClientesLoc} onCloseModal={(data) => { selecionar(data, setSeguro, mapaClientes); setShowClientesLoc(false); }}/>
        <FornecedoresLoc showModal={showSeguradorasLoc} onCloseModal={(data) => { selecionar(data, setSeguro, mapaSeguradoras); setShowSeguradorasLoc(false); }}/>
        <SegurosTiposLoc showModal={showTiposLoc} onCloseModal={(data) => { selecionar(data, setSeguro, mapaTipos); setShowTiposLoc(false); }}/>
        <VendedoresLoc showModal={showVendedoresLoc} onCloseModal={(data) => { selecionar(data, setSeguro, mapaVendedores); setShowVendedoresLoc(false); }}/>
        <CondicoesLoc showModal={showCondicoesLoc} onCloseModal={(data) => { selecionar(data, setSeguro, mapaCondicoes); setShowCondicoesLoc(false); }}/>

        <PettModal show={showCancelar} size="md" position="top" title="Cancelar apólice" onHide={() => setShowCancelar(false)}>
            <div className="row g-1 mb-1">
                <PettFieldDate size="col-6" label="DATA DO CANCELAMENTO" name="DTCANCELAMENTO" value={cancelamento.DTCANCELAMENTO} set={setCancelamento}/>
            </div>
            <div className="row g-1 mb-1">
                <PettFieldTextArea size="col-12" label="MOTIVO (MÍNIMO 15 CARACTERES)" name="MOTIVO" value={cancelamento.MOTIVO} set={setCancelamento} rows="5"/>
            </div>
            <PettModal.Footer>
                <PettButton caption="Confirmar" icone="checkmark" click={efetuarCancelamento}/>
                <PettButton caption="Cancelar" icone="cancel" click={() => setShowCancelar(false)}/>
            </PettModal.Footer>
        </PettModal>

        <PettModal show={showEndosso} size="md" position="top" title="Inserir endosso" onHide={() => setShowEndosso(false)}>
            <p>Um novo seguro será gerado como endosso desta apólice, com os mesmos dados e a emissão de hoje.</p>
            <div className="row g-1 mb-1">
                <PettFieldText size="col-12" label="NÚMERO DO ENDOSSO" name="NUMERO" value={endosso.NUMERO} set={setEndosso} length="20"/>
            </div>
            <PettModal.Footer>
                <PettButton caption="Gerar" icone="checkmark" click={gerarEndosso}/>
                <PettButton caption="Cancelar" icone="cancel" click={() => setShowEndosso(false)}/>
            </PettModal.Footer>
        </PettModal>

        <PettModal show={!!parcela} size="md" position="top" title={`Parcela ${parcela?.SGP_PARCELA ?? ''}`} onHide={() => setParcela(null)}>
            <PettIf condicional={!!parcela}>
                <div className="row g-1 mb-1">
                    <PettFieldDate size="col-6" label="VENCIMENTO" name="SGP_DTVENCIMENTO" value={parcela?.SGP_DTVENCIMENTO} set={setParcela}/>
                    <PettFieldMoney size="col-6" label="VALOR" name="SGP_VALOR" value={parcela?.SGP_VALOR} set={setParcela}/>
                </div>
                <div className="row g-1 mb-1">
                    <PettFieldDate size="col-6" label="PAGAMENTO" name="SGP_DTPAGAMENTO" value={parcela?.SGP_DTPAGAMENTO} set={setParcela}/>
                    <PettFieldDate size="col-6" label="RECEBIMENTO" name="SGP_DTRECEBIMENTO" value={parcela?.SGP_DTRECEBIMENTO} set={setParcela}/>
                </div>
                <div className="row g-1 mb-1">
                    <PettFieldDrop size="col-6" label="STATUS" name="SGP_STATUS" value={parcela?.SGP_STATUS} set={setParcela} options={selectStatusParcela}/>
                </div>
                <p className="mt-2 mb-0">As comissões da parcela são recalculadas pelos percentuais do seguro.</p>
            </PettIf>
            <PettModal.Footer>
                <PettButton caption="Salvar" icone="checkmark" click={salvarParcela}/>
                <PettButton caption="Cancelar" icone="cancel" click={() => setParcela(null)}/>
            </PettModal.Footer>
        </PettModal>

        <SegurosParcelasBaixar showModal={showBaixar} onCloseModal={(alterou) => {
            setShowBaixar(false);
            if (alterou && operacao==="visualizar") visualizar(seguro.SEG_CODIGO);
        }}/>
        <SegurosAnexos showModal={showAnexos} seguro={seguro} onCloseModal={() => setShowAnexos(false)}/>
        <SegurosRel showModal={showRel} onCloseModal={() => setShowRel(false)}
            cliente={operacao==="visualizar" ? seguro.SEG_CLIENTE : ''} nomeCliente={seguro.CLI_NOME}/>
    </>
}

export default Seguros;
