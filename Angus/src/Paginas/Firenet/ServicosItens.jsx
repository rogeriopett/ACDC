//Atualizacoes:
//2026.12.18 - Criado a partir do FormServicosItens do Firenet (ops visualizarItem/inserirItem/atualizarItem/excluirItem de
//             firenet/servicos), no layout do VendasItens: produto, fiscal, quantidade e valores e as abas ICMS, IPI, PIS,
//             COFINS, ISS, IBS/CBS, IS e Informacoes Adicionais. O valor unitario segue a tabela de preco da OS.
import { useContext, useEffect, useRef, useState } from 'react';

import { PettButton } from 'pett-componentes';
import { PettFieldDrop } from 'pett-componentes';
import { PettFieldFloat } from 'pett-componentes';
import { PettFieldLoc } from 'pett-componentes';
import { PettFieldMoney } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettFieldTextArea } from 'pett-componentes';
import { PettIf } from 'pett-componentes';
import { PettModal } from 'pett-componentes';
import { PettTab } from 'pett-componentes';
import { PettTabPanel } from 'pett-componentes';

import Api from '../../Api';
import { AuthContext } from '../../Contextos/Auth';
import { useLocalizar, ALMOXARIFADOS, CLASSFISCAL, ICMS, IPI, ISS, NATUREZAS, PISCOFINS, PRODUTOS } from '../../Hooks/useLocalizar';
import { useTabela } from '../../Hooks/useTabela';
import AlmoxarifadosLoc from '../../Componentes/Localizadores/AlmoxarifadosLoc';
import BeneficiosLoc from '../../Componentes/Localizadores/BeneficiosLoc';
import CidadesLoc from '../../Componentes/Localizadores/CidadesLoc';
import ClassFiscalLoc from '../../Componentes/Localizadores/ClassFiscalLoc';
import IcmsLoc from '../../Componentes/Localizadores/IcmsLoc';
import IpiLoc from '../../Componentes/Localizadores/IpiLoc';
import IssLoc from '../../Componentes/Localizadores/IssLoc';
import NaturezasLoc from '../../Componentes/Localizadores/NaturezasLoc';
import PaisesLoc from '../../Componentes/Localizadores/PaisesLoc';
import PisCofinsLoc from '../../Componentes/Localizadores/PisCofinsLoc';
import ProdutosLoc from '../../Componentes/Localizadores/ProdutosLoc';
import RegrasFiscaisLoc from '../../Componentes/Localizadores/RegrasFiscaisLoc';
import { selectIndicadorIss, selectModalidade, selectModalidadeST, selectOrigem, selectSimNao } from '../../Combox';
import { tratarCatch } from '../../Funcoes';
import './ItensModal.css';

const mapaAlmoxarifados = { SEI_ALMOXARIFADO: 'ALM_CODIGO', ALM_DESCRICAO: 'ALM_DESCRICAO' };
const mapaBeneficios    = { SEI_BENEFICIO: 'BEN_CODIGO' };
const mapaCidades       = { SEI_CIDADEISS: 'CID_CODIGO' };
const mapaClassFiscal   = { SEI_CLASSFISCAL: 'CLF_CODIGO', CLF_DESCRICAO: 'CLF_DESCRICAO', SEI_EXCECAO: 'CLF_EXCECAO' };
const mapaIcms          = { SEI_CSTICMS: 'ICM_CODIGO', ICM_DESCRICAO: 'ICM_DESCRICAO' };
const mapaIpi           = { SEI_CSTIPI: 'IPI_CODIGO', IPI_DESCRICAO: 'IPI_DESCRICAO' };
const mapaIss           = { SEI_TIPOISS: 'ISS_CODIGO', ISS_DESCRICAO: 'ISS_DESCRICAO' };
const mapaNaturezas     = { SEI_CFOP: 'NAT_CODIGO', NAT_DESCRICAO: 'NAT_DESCRICAO' };
const mapaPaises        = { SEI_PAISISS: 'PAI_CODIGO' };
const mapaPis           = { SEI_CSTPIS: 'PIS_CODIGO', PIS_DESCRICAO: 'PIS_DESCRICAO' };
const mapaCofins        = { SEI_CSTCOFINS: 'PIS_CODIGO', PIS_DESCRICAO1: 'PIS_DESCRICAO' };
const mapaProdutos      = {
    SEI_ALIQCOFINS: 'PRO_ALIQCOFINS',
    SEI_ALIQCOFINSST: 'PRO_ALIQCOFINSST',
    SEI_ALIQFCP: 'PRO_ALIQFCP',
    SEI_ALIQFCPST: 'PRO_ALIQFCPST',
    SEI_ALIQICMS: 'PRO_ALIQICMS',
    SEI_ALIQICMSADICST: 'PRO_ALIQICMSADICST',
    SEI_ALIQICMSRED: 'PRO_ALIQICMSRED',
    SEI_ALIQICMSST: 'PRO_ALIQICMSST',
    SEI_ALIQICMSINTER: 'PRO_ALIQICMSINTER',
    SEI_ALIQICMSINTERPART: 'PRO_ALIQICMSINTERPART',
    SEI_ALIQIPI: 'PRO_ALIQIPI',
    SEI_ALIQISS: 'PRO_ALIQISS',
    SEI_ALIQPIS: 'PRO_ALIQPIS',
    SEI_ALIQPISST: 'PRO_ALIQPISST',
    SEI_CEST: 'PRO_CEST',
    SEI_CLASSFISCAL: 'PRO_CLASSFISCAL',
    SEI_CODIGOBARRAS: 'PRO_CODIGOBARRAS',
    SEI_CODIGOFAB: 'PRO_CODIGOFAB',
    SEI_COMPOEBASEICMS: 'PRO_COMPOEBASEICMS',
    SEI_COMPOEBASEICMSST: 'PRO_COMPOEBASEICMSST',
    SEI_CONVERSAO: 'PRO_CONVERSAO',
    SEI_CSTCOFINS: 'PRO_CSTCOFINS',
    SEI_CSTICMS: 'PRO_CSTICMS',
    SEI_CSTIPI: 'PRO_CSTIPI',
    SEI_CSTPIS: 'PRO_CSTPIS',
    SEI_DESCMAX: 'PRO_DESCMAX',
    SEI_DESCRICAO: 'PRO_NOME',
    SEI_ENQUADRAMENTOIPI: 'PRO_ENQUADRAMENTOIPI',
    SEI_EXCECAO: 'PRO_EXCECAO',
    SEI_FCI: 'PRO_FCI',
    SEI_INCENTIVOISS: 'PRO_INCENTIVOISS',
    SEI_INDICADORISS: 'PRO_INDICADORISS',
    SEI_INFOADICIONAL: 'PRO_OBSERVACOES',
    SEI_LOCALIZACAO: 'PRO_LOCALIZACAO',
    SEI_MODICMS: 'PRO_MODICMS',
    SEI_MODICMSST: 'PRO_MODICMSST',
    SEI_ORIGEM: 'PRO_ORIGEM',
    SEI_PESO: 'PRO_PESO',
    SEI_PRECOCUSTO: 'PRO_PRECOCUSTO',
    SEI_PRODUTO: 'PRO_CODIGO',
    SEI_PRODUTOREAL: 'PRO_PRODUTOREAL',
    SEI_TIPO: 'PRO_TIPO',
    SEI_TIPOISS: 'PRO_TIPOISS',
    SEI_UNIDADE: 'PRO_UNIDADE',
    SEI_VALORUNIT: 'PRO_PRECOVENDA',
    CLF_DESCRICAO: 'CLF_DESCRICAO',
    ICM_DESCRICAO: 'ICM_DESCRICAO',
    IPI_DESCRICAO: 'IPI_DESCRICAO',
    ISS_DESCRICAO: 'ISS_DESCRICAO',
    PIS_DESCRICAO: 'PIS_DESCRICAO',
    PIS_DESCRICAO1: 'PIS_DESCRICAO1',
    PRO_ESTOQUEATUAL: 'PRO_ESTOQUEATUAL',
};

// campos digitados do item (o Phill grava os SEI_ que vierem; bases e valores sao recalculados la).
const vazio = {
    SEI_CODIGO: '',
    SEI_SERVICO: '',
    SEI_SEQUENCIA: '',
    SEI_PRODUTO: '',
    SEI_PRODUTOREAL: '',
    SEI_DESCRICAO: '',
    SEI_COMPLEMENTO: '',
    SEI_CODIGOFAB: '',
    SEI_CODIGOBARRAS: '',
    SEI_UNIDADE: '',
    SEI_TIPO: '',
    SEI_CONVERSAO: '',
    SEI_ALMOXARIFADO: '',
    SEI_LOTE: '',
    SEI_LOCALIZACAO: '',
    SEI_PESO: '0',
    SEI_CEST: '',
    SEI_CFOP: '',
    SEI_CLASSFISCAL: '',
    SEI_EXCECAO: '0',
    SEI_BENEFICIO: '',
    SEI_FCI: '',
    SEI_DESCMAX: '',
    SEI_PRECOCUSTO: '0',
    SEI_QUANTIDADE: 1,   // numero: texto o PettFieldFloat le como digitos (com 3 casas, '1' vira 0,001)
    SEI_VALORUNIT: '0',
    SEI_DESCPORC: '0',
    SEI_DESCVALOR: '0',
    SEI_VALORFRETE: '0',
    SEI_VALORSEGURO: '0',
    SEI_VALORACESSORIAS: '0',
    SEI_COMPOETOTAL: 'S',
    SEI_CSTICMS: '',
    SEI_ORIGEM: '',
    SEI_MODICMS: '',
    SEI_MODICMSST: '',
    SEI_COMPOEBASEICMS: 'N',
    SEI_COMPOEBASEICMSST: 'N',
    SEI_ALIQICMS: '0',
    SEI_ALIQICMSRED: '0',
    SEI_ALIQICMSINTER: '0',
    SEI_ALIQICMSINTERPART: '0',
    SEI_ALIQICMSST: '0',
    SEI_ALIQICMSADICST: '0',
    SEI_ALIQFCP: '0',
    SEI_ALIQFCPST: '0',
    SEI_CSTIPI: '',
    SEI_ALIQIPI: '0',
    SEI_ENQUADRAMENTOIPI: '',
    SEI_CSTPIS: '',
    SEI_ALIQPIS: '0',
    SEI_ALIQPISST: '0',
    SEI_CSTCOFINS: '',
    SEI_ALIQCOFINS: '0',
    SEI_ALIQCOFINSST: '0',
    SEI_TIPOISS: '',
    SEI_INDICADORISS: '',
    SEI_INCENTIVOISS: 'N',
    SEI_ALIQISS: '0',
    SEI_VALORISSDEDUCAO: '0',
    SEI_VALORISSRETENCAO: '0',
    SEI_VALORISSOUTROS: '0',
    SEI_VALORISSDESCCOND: '0',
    SEI_VALORISSDESCINCOND: '0',
    SEI_CIDADEISS: '',
    SEI_PAISISS: '',
    SEI_SERVICOISS: '',
    SEI_PROCESSOISS: '',
    SEI_INFOADICIONAL: '',
    // reforma tributaria: so os campos digitados.
    SEI_CLASSTRIBIBSCBS: '',
    SEI_CLASSTRIBIS: '',
    SEI_IBSCREDITOPRES: '',
    SEI_CBSCREDITOPRES: '',
    SEI_ALIQIBSMUN: '0',
    SEI_ALIQIBSMUNDIF: '0',
    SEI_ALIQIBSMUNRED: '0',
    SEI_ALIQIBSUF: '0',
    SEI_ALIQIBSUFDIF: '0',
    SEI_ALIQIBSUFRED: '0',
    SEI_ALIQCBS: '0',
    SEI_ALIQCBSDIF: '0',
    SEI_ALIQCBSRED: '0',
    SEI_ALIQIBSCREDPRES: '0',
    SEI_ALIQCBSCREDPRES: '0',
    SEI_VALORIBSMUNDEV: '0',
    SEI_VALORIBSUFDEV: '0',
    SEI_VALORCBSDEV: '0',
    SEI_VALORIBSCREDPRES: '0',
    SEI_VALORIBSCREDPRESSUS: '0',
    SEI_VALORCBSCREDPRES: '0',
    SEI_VALORCBSCREDPRESSUS: '0',
    SEI_ALIQIS: '0',
    SEI_ALIQISESP: '0',
};

const camposGravados = Object.keys(vazio);

// Campos enviados ao salvar: os do vazio + a OS.
const transformarDados = (dados) => ({
    ...Object.fromEntries(camposGravados.map((campo) => [campo, dados[campo] ?? ''])),
    SER_CODIGO: dados.SEI_SERVICO ?? '',
});

function ServicosItens(props) {
    const { servico, item, showModal, onCloseModal } = props;
    const { logout, empresaSelecionada } = useContext(AuthContext);
    const { localizar, selecionar } = useLocalizar();
    const {
        disableFields,
        editar,
        excluir,
        inserir,
        registro: itemModal,
        salvar,
        setRegistro: setItemModal,
        visualizar,
    } = useTabela('firenet/servicos', vazio, ['SER_CODIGO', 'SEI_CODIGO'], 'SEI_DESCRICAO', transformarDados, null, {
        ops: { visualizar: 'visualizarItem', inserir: 'inserirItem', atualizar: 'atualizarItem', excluir: 'excluirItem' },
        aoSalvar: onCloseModal, //devolve a OS atualizada para a tela.
    });

    // produto cuja regra fiscal ja esta no item: so reaplica a regra quando o produto muda (como no Firenet).
    const produtoRegra = useRef('');
    // a OS baixada nao muda os itens (o Phill confere).
    const podeAlterar = servico.SER_STATUS !== 'B';

    const [ showAlmoxarifadosLoc, setShowAlmoxarifadosLoc ] = useState(false);
    const [ showBeneficiosLoc, setShowBeneficiosLoc ] = useState(false);
    const [ showCidadesLoc, setShowCidadesLoc ] = useState(false);
    const [ showClassFiscalLoc, setShowClassFiscalLoc ] = useState(false);
    const [ showCofinsLoc, setShowCofinsLoc ] = useState(false);
    const [ showIcmsLoc, setShowIcmsLoc ] = useState(false);
    const [ showIpiLoc, setShowIpiLoc ] = useState(false);
    const [ showIssLoc, setShowIssLoc ] = useState(false);
    const [ showNaturezasLoc, setShowNaturezasLoc ] = useState(false);
    const [ showPaisesLoc, setShowPaisesLoc ] = useState(false);
    const [ showPisLoc, setShowPisLoc ] = useState(false);
    const [ showProdutosLoc, setShowProdutosLoc ] = useState(false);
    const [ showRegrasFiscaisLoc, setShowRegrasFiscaisLoc ] = useState(false);

    // Ao abrir: item existente e carregado (editavel se a OS nao estiver baixada); o novo recebe o CFOP e o almoxarifado padrao.
    useEffect(() => {
        produtoRegra.current = String(item.SEI_PRODUTO ?? '');
        if (item.SEI_CODIGO !== '') {
            const chave = { SER_CODIGO: servico.SER_CODIGO, SEI_CODIGO: item.SEI_CODIGO };
            podeAlterar ? editar(chave) : visualizar(chave);
        } else {
            inserir({ SEI_SERVICO: servico.SER_CODIGO });
            padroesItem();
        }
        //eslint-disable-next-line
    },[item]);

    // item novo: CFOP e almoxarifado padrao dos parametros (op parametros), como o AfterInsert da TBServicosItens do Firenet.
    async function padroesItem() {
        const formData = new FormData();
        formData.set('op', 'parametros');
        formData.set('empresa', empresaSelecionada.value);
        try {
            const response = await Api.post('firenet/servicos', formData);
            if (response.data.erro === 'S') throw response;
            const p = response.data.msg ?? {};
            setItemModal(prev => String(prev.SEI_CODIGO ?? '') !== '' ? prev : {
                ...prev,
                SEI_CFOP: prev.SEI_CFOP || String(p.PAR_CFOPPADRAO ?? ''),
                SEI_ALMOXARIFADO: prev.SEI_ALMOXARIFADO || String(p.PAR_ALMOXARIFADOPADRAO ?? ''),
                ALM_DESCRICAO: prev.SEI_ALMOXARIFADO ? prev.ALM_DESCRICAO : (p.ALM_DESCRICAO ?? ''),
            });
        } catch (error) {
            tratarCatch('ServicosItens parametros', error, logout);
        }
    }

    // Campos da reforma tributaria pela regra fiscal (op regrafiscal): a do produto ou, com RGF_CODIGO, a escolhida no botao.
    async function buscarRegraFiscal(campos) {
        const formData = new FormData();
        formData.set('op', 'regrafiscal');
        formData.set('empresa', empresaSelecionada.value);
        formData.set('SER_CODIGO', servico.SER_CODIGO);
        for (const campo in campos) formData.set(campo, campos[campo]);
        try {
            const response = await Api.post('firenet/servicos', formData);
            if (response.data.erro === 'S') throw response;
            setItemModal(prev => ({ ...prev, ...response.data.msg }));
        } catch (error) {
            tratarCatch('ServicosItens regrafiscal', error, logout);
        }
    }

    function aplicarRegraFiscal(produto) {
        const codigo = String(produto ?? '');
        if (codigo === '' || codigo === produtoRegra.current) return;
        produtoRegra.current = codigo;
        buscarRegraFiscal({ PRO_CODIGO: codigo });
    }

    function regrasFiscaisLocClose(data) {
        setShowRegrasFiscaisLoc(false);
        if (data.LOC === true) buscarRegraFiscal({ RGF_CODIGO: data.RGF_CODIGO });
    }

    // tabela de preco da OS (SER_TABELAPRECO): V = preco de venda, 1 a 6 = tabelas 1 a 6 do produto.
    const tabelaPreco = String(servico?.SER_TABELAPRECO ?? '').trim();
    const campoPreco = ['1','2','3','4','5','6'].includes(tabelaPreco) ? 'PRO_PRECO' + tabelaPreco : 'PRO_PRECOVENDA';
    const mapaProdutosOS = { ...mapaProdutos, SEI_VALORUNIT: campoPreco };

    async function produtoBlur(e) {
        const codigo = e.target.value;
        await localizar(PRODUTOS, codigo, setItemModal, mapaProdutosOS);
        aplicarRegraFiscal(codigo);
    }

    function produtosLocClose(data) {
        selecionar(data, setItemModal, mapaProdutosOS);
        setShowProdutosLoc(false);
        if (data.LOC === true) aplicarRegraFiscal(data.PRO_CODIGO);
    }

    const hExcluir  = () => excluir({ ...itemModal, SER_CODIGO: servico.SER_CODIGO }, onCloseModal);
    const hCancelar = () => onCloseModal({});

    const tituloItem = String(itemModal?.SEI_CODIGO ?? '') !== ''
        ? 'Item ' + (itemModal.SEI_SEQUENCIA ?? '') + ' da OS ' + servico.SER_CODIGO
        : 'Incluir item na OS ' + servico.SER_CODIGO;

    return <>
        <PettIf condicional={itemModal}>
            <PettModal show={showModal} title={tituloItem} size="xl" fechar={false}>
                <div className="row g-2 mb-3">
                    <div className="col-lg-8 col-12 d-flex flex-column gap-2">
                        <div className="item-bloco">
                            <div className="item-secao">Produto</div>
                            <div className="row g-1 mb-1">
                                <PettFieldLoc size="col-md-3 col-4" label="PRODUTO" name="SEI_PRODUTO" value={itemModal.SEI_PRODUTO} set={setItemModal} keyfilter="int" onClick={() => setShowProdutosLoc(true)} onBlur={produtoBlur} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldText size="col-md-9 col-8" label="NOME PRODUTO" name="SEI_DESCRICAO" value={itemModal.SEI_DESCRICAO} readOnly disabled/>
                            </div>
                            <div className="row g-1 mb-1">
                                <PettFieldText size="col-12" label="COMPLEMENTO" name="SEI_COMPLEMENTO" value={itemModal.SEI_COMPLEMENTO} set={setItemModal} readOnly={disableFields} disabled={disableFields}/>
                            </div>
                            <div className="row g-1 mb-1">
                                <PettFieldText size="col-md-3 col-6" label="CÓDIGO FAB." name="SEI_CODIGOFAB" value={itemModal.SEI_CODIGOFAB} readOnly disabled/>
                                <PettFieldText size="col-md-3 col-6" label="CÓDIGO BARRAS" name="SEI_CODIGOBARRAS" value={itemModal.SEI_CODIGOBARRAS} readOnly disabled/>
                                <PettFieldText size="col-md-3 col-6" label="UNIDADE" name="SEI_UNIDADE" value={itemModal.SEI_UNIDADE} readOnly disabled/>
                                <PettFieldText size="col-md-3 col-6" label="TIPO" name="SEI_TIPO" value={itemModal.SEI_TIPO==='P' ? 'P - PRODUTO' : itemModal.SEI_TIPO==='S' ? 'S - SERVIÇO' : itemModal.SEI_TIPO} readOnly disabled/>
                            </div>
                            <div className="row g-1 mb-1">
                                <PettFieldLoc size="col-md-3 col-4" label="ALMOXARIFADO" name="SEI_ALMOXARIFADO" value={itemModal.SEI_ALMOXARIFADO} set={setItemModal} keyfilter="int" onClick={() => setShowAlmoxarifadosLoc(true)} onBlur={(e) => localizar(ALMOXARIFADOS, e.target.value, setItemModal, mapaAlmoxarifados)} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldText size="col-md-6 col-8" label="DESCRIÇÃO ALMOXARIFADO" name="ALM_DESCRICAO" value={itemModal.ALM_DESCRICAO} readOnly disabled/>
                                <PettFieldText size="col-md-3 col-12" label="ESTOQUE ATUAL" name="PRO_ESTOQUEATUAL" value={itemModal.PRO_ESTOQUEATUAL} readOnly disabled/>
                            </div>
                            <div className="row g-1">
                                <PettFieldText size="col-md-4 col-4" label="LOTE" name="SEI_LOTE" value={itemModal.SEI_LOTE} set={setItemModal} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldFloat size="col-md-4 col-4" label="PESO" name="SEI_PESO" value={itemModal.SEI_PESO} set={setItemModal} minDigits={3} maxDigits={3} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldText size="col-md-4 col-4" label="CÓD. CEST" name="SEI_CEST" value={itemModal.SEI_CEST} set={setItemModal} readOnly={disableFields} disabled={disableFields}/>
                            </div>
                        </div>

                        <div className="item-bloco">
                            <div className="item-secao">Fiscal</div>
                            <div className="row g-1 mb-1">
                                <PettFieldLoc size="col-md-3 col-4" label="CFOP" name="SEI_CFOP" value={itemModal.SEI_CFOP} set={setItemModal} onClick={() => setShowNaturezasLoc(true)} onBlur={(e) => localizar(NATUREZAS, e.target.value, setItemModal, mapaNaturezas)} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldText size="col-md-9 col-8" label="DESCRIÇÃO CFOP" name="NAT_DESCRICAO" value={itemModal.NAT_DESCRICAO} readOnly disabled/>
                            </div>
                            <div className="row g-1 mb-1">
                                <PettFieldLoc size="col-md-3 col-4" label="CLASS. FISCAL" name="SEI_CLASSFISCAL" value={itemModal.SEI_CLASSFISCAL} set={setItemModal} onClick={() => setShowClassFiscalLoc(true)} onBlur={(e) => localizar(CLASSFISCAL, e.target.value, setItemModal, mapaClassFiscal)} readOnly={disableFields} disabled={disableFields} mask="99999999"/>
                                <PettFieldText size="col-md-7 col-8" label="DESCRIÇÃO CLASS. FISCAL" name="CLF_DESCRICAO" value={itemModal.CLF_DESCRICAO} readOnly disabled/>
                                <PettFieldText size="col-md-2 col-12" label="EXCEÇÃO" name="SEI_EXCECAO" value={itemModal.SEI_EXCECAO} readOnly disabled/>
                            </div>
                            <div className="row g-1">
                                <PettFieldLoc size="col-md-4 col-12" label="BENEFÍCIO" name="SEI_BENEFICIO" value={itemModal.SEI_BENEFICIO} set={setItemModal} onClick={() => setShowBeneficiosLoc(true)} readOnly disabled={disableFields}/>
                            </div>
                        </div>
                    </div>

                    <div className="col-lg-4 col-12">
                        <div className="item-bloco h-100">
                            <div className="item-secao">Quantidade e valores</div>
                            <div className="row g-1 mb-1">
                                <PettFieldFloat size="col-6" label="QUANTIDADE" name="SEI_QUANTIDADE" value={itemModal.SEI_QUANTIDADE} set={setItemModal} minDigits={3} maxDigits={3} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldMoney size="col-6" label="VALOR UNITÁRIO" name="SEI_VALORUNIT" value={itemModal.SEI_VALORUNIT} set={setItemModal} readOnly={disableFields} disabled={disableFields}/>
                            </div>
                            <div className="row g-1 mb-1">
                                <PettFieldFloat size="col-6" label="% DESCONTO" name="SEI_DESCPORC" value={itemModal.SEI_DESCPORC} set={setItemModal} minDigits={2} maxDigits={2} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldMoney size="col-6" label="VALOR DESCONTO" name="SEI_DESCVALOR" value={itemModal.SEI_DESCVALOR} set={setItemModal} readOnly={disableFields} disabled={disableFields}/>
                            </div>
                            <div className="row g-1 mb-1">
                                <PettFieldMoney size="col-6" label="VALOR FRETE" name="SEI_VALORFRETE" value={itemModal.SEI_VALORFRETE} set={setItemModal} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldMoney size="col-6" label="VALOR SEGURO" name="SEI_VALORSEGURO" value={itemModal.SEI_VALORSEGURO} set={setItemModal} readOnly={disableFields} disabled={disableFields}/>
                            </div>
                            <div className="row g-1 mb-1">
                                <PettFieldMoney size="col-6" label="VALOR ACESSÓRIAS" name="SEI_VALORACESSORIAS" value={itemModal.SEI_VALORACESSORIAS} set={setItemModal} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldMoney size="col-6" label="VALOR COMISSÃO" name="SEI_VALORCOMISSAO" value={itemModal.SEI_VALORCOMISSAO} readOnly disabled/>
                            </div>
                            <div className="row g-1 mb-1">
                                <PettFieldMoney size="col-6" label="TOTAL BRUTO" name="SEI_VALORTOTALBRUTO" value={itemModal.SEI_VALORTOTALBRUTO} readOnly disabled/>
                                <PettFieldMoney size="col-6" label="VALOR TRIBUTOS" name="SEI_VALORTRIBUTOS" value={itemModal.SEI_VALORTRIBUTOS} readOnly disabled/>
                            </div>
                            <div className="row g-1 item-total">
                                <PettFieldMoney size="col-12" label="VALOR TOTAL DO ITEM" name="SEI_VALORTOTAL" value={itemModal.SEI_VALORTOTAL} inputClass="fw-bold" readOnly disabled/>
                            </div>
                        </div>
                    </div>
                </div>

                <PettTab>
                    <PettTabPanel header="ICMS">
                        <div className="row g-1">
                            <PettFieldLoc size="col-lg-2 col-md-2 col-sm-12" label="CST ICMS" name="SEI_CSTICMS" value={itemModal.SEI_CSTICMS} set={setItemModal} onClick={() => setShowIcmsLoc(true)} onBlur={(e) => localizar(ICMS, e.target.value, setItemModal, mapaIcms)} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldText size="col-lg-4 col-md-4 col-sm-12" label="DESCRIÇÃO CST ICMS" name="ICM_DESCRICAO" value={itemModal.ICM_DESCRICAO} readOnly disabled/>
                            <PettFieldDrop size="col-lg-6 col-md-6 col-sm-12" label="ORIGEM" name="SEI_ORIGEM" value={itemModal.SEI_ORIGEM} set={setItemModal} options={selectOrigem} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldDrop size="col-lg-6 col-md-6 col-sm-12" label="MODALIDADE" name="SEI_MODICMS" value={itemModal.SEI_MODICMS} set={setItemModal} options={selectModalidade} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldDrop size="col-lg-6 col-md-6 col-sm-12" label="MODALIDADE ST" name="SEI_MODICMSST" value={itemModal.SEI_MODICMSST} set={setItemModal} options={selectModalidadeST} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldDrop size="col-lg-2 col-md-3 col-sm-4" label="COMPÕE BASE" name="SEI_COMPOEBASEICMS" value={itemModal.SEI_COMPOEBASEICMS} set={setItemModal} options={selectSimNao} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldDrop size="col-lg-2 col-md-3 col-sm-4" label="COMPÕE BASE ST" name="SEI_COMPOEBASEICMSST" value={itemModal.SEI_COMPOEBASEICMSST} set={setItemModal} options={selectSimNao} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="BASE CÁLCULO" name="SEI_BASEICMS" value={itemModal.SEI_BASEICMS} readOnly disabled/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="BASE CÁLCULO ST" name="SEI_BASEICMSST" value={itemModal.SEI_BASEICMSST} readOnly disabled/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. ICMS" name="SEI_ALIQICMS" value={itemModal.SEI_ALIQICMS} set={setItemModal} minDigits={2} maxDigits={2} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="% REDUÇÃO BASE" name="SEI_ALIQICMSRED" value={itemModal.SEI_ALIQICMSRED} set={setItemModal} minDigits={2} maxDigits={2} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. INTERESTADUAL" name="SEI_ALIQICMSINTER" value={itemModal.SEI_ALIQICMSINTER} set={setItemModal} minDigits={2} maxDigits={2} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. INT. PARTILHA" name="SEI_ALIQICMSINTERPART" value={itemModal.SEI_ALIQICMSINTERPART} set={setItemModal} minDigits={2} maxDigits={2} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. ICMS ST" name="SEI_ALIQICMSST" value={itemModal.SEI_ALIQICMSST} set={setItemModal} minDigits={2} maxDigits={2} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="MARGEM ADIC. ST" name="SEI_ALIQICMSADICST" value={itemModal.SEI_ALIQICMSADICST} set={setItemModal} minDigits={2} maxDigits={2} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. FCP" name="SEI_ALIQFCP" value={itemModal.SEI_ALIQFCP} set={setItemModal} minDigits={2} maxDigits={2} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. FCP ST" name="SEI_ALIQFCPST" value={itemModal.SEI_ALIQFCPST} set={setItemModal} minDigits={2} maxDigits={2} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR ICMS" name="SEI_VALORICMS" value={itemModal.SEI_VALORICMS} readOnly disabled/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR ICMS ST" name="SEI_VALORICMSST" value={itemModal.SEI_VALORICMSST} readOnly disabled/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="ICMS REMETENTE" name="SEI_VALORICMSUFREMET" value={itemModal.SEI_VALORICMSUFREMET} readOnly disabled/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="ICMS DESTINATÁRIO" name="SEI_VALORICMSUFDEST" value={itemModal.SEI_VALORICMSUFDEST} readOnly disabled/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR FCP" name="SEI_VALORFCP" value={itemModal.SEI_VALORFCP} readOnly disabled/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR FCP ST" name="SEI_VALORFCPST" value={itemModal.SEI_VALORFCPST} readOnly disabled/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="CRÉDITO ICMS SN" name="SEI_VALORICMSCREDSN" value={itemModal.SEI_VALORICMSCREDSN} readOnly disabled/>
                        </div>
                    </PettTabPanel>
                    <PettTabPanel header="IPI">
                        <div className="row g-1">
                            <PettFieldLoc size="col-lg-2 col-md-2 col-sm-12" label="CST IPI" name="SEI_CSTIPI" value={itemModal.SEI_CSTIPI} set={setItemModal} onClick={() => setShowIpiLoc(true)} onBlur={(e) => localizar(IPI, e.target.value, setItemModal, mapaIpi)} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldText size="col-lg-4 col-md-4 col-sm-12" label="DESCRIÇÃO CST IPI" name="IPI_DESCRICAO" value={itemModal.IPI_DESCRICAO} readOnly disabled/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="BASE CALC." name="SEI_BASEIPI" value={itemModal.SEI_BASEIPI} readOnly disabled/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR IPI" name="SEI_VALORIPI" value={itemModal.SEI_VALORIPI} readOnly disabled/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. IPI" name="SEI_ALIQIPI" value={itemModal.SEI_ALIQIPI} set={setItemModal} minDigits={2} maxDigits={2} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldText size="col-lg-2 col-md-3 col-sm-4" label="ENQUADRAMENTO" name="SEI_ENQUADRAMENTOIPI" value={itemModal.SEI_ENQUADRAMENTOIPI} set={setItemModal} keyfilter="int" readOnly={disableFields} disabled={disableFields}/>
                        </div>
                    </PettTabPanel>
                    <PettTabPanel header="PIS">
                        <div className="row g-1">
                            <PettFieldLoc size="col-lg-2 col-md-2 col-sm-12" label="CST PIS" name="SEI_CSTPIS" value={itemModal.SEI_CSTPIS} set={setItemModal} onClick={() => setShowPisLoc(true)} onBlur={(e) => localizar(PISCOFINS, e.target.value, setItemModal, mapaPis)} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldText size="col-lg-4 col-md-4 col-sm-12" label="DESCRIÇÃO CST PIS" name="PIS_DESCRICAO" value={itemModal.PIS_DESCRICAO} readOnly disabled/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="BASE CALC." name="SEI_BASEPIS" value={itemModal.SEI_BASEPIS} readOnly disabled/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR PIS" name="SEI_VALORPIS" value={itemModal.SEI_VALORPIS} readOnly disabled/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. PIS" name="SEI_ALIQPIS" value={itemModal.SEI_ALIQPIS} set={setItemModal} minDigits={2} maxDigits={2} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="BASE CALC. ST" name="SEI_BASEPISST" value={itemModal.SEI_BASEPISST} readOnly disabled/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR PIS ST" name="SEI_VALORPISST" value={itemModal.SEI_VALORPISST} readOnly disabled/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. PIS ST" name="SEI_ALIQPISST" value={itemModal.SEI_ALIQPISST} set={setItemModal} minDigits={2} maxDigits={2} readOnly={disableFields} disabled={disableFields}/>
                        </div>
                    </PettTabPanel>
                    <PettTabPanel header="COFINS">
                        <div className="row g-1">
                            <PettFieldLoc size="col-lg-2 col-md-2 col-sm-12" label="CST COFINS" name="SEI_CSTCOFINS" value={itemModal.SEI_CSTCOFINS} set={setItemModal} onClick={() => setShowCofinsLoc(true)} onBlur={(e) => localizar(PISCOFINS, e.target.value, setItemModal, mapaCofins)} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldText size="col-lg-4 col-md-4 col-sm-12" label="DESCRIÇÃO CST COFINS" name="PIS_DESCRICAO1" value={itemModal.PIS_DESCRICAO1} readOnly disabled/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="BASE CALC." name="SEI_BASECOFINS" value={itemModal.SEI_BASECOFINS} readOnly disabled/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR COFINS" name="SEI_VALORCOFINS" value={itemModal.SEI_VALORCOFINS} readOnly disabled/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. COFINS" name="SEI_ALIQCOFINS" value={itemModal.SEI_ALIQCOFINS} set={setItemModal} minDigits={2} maxDigits={2} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="BASE CALC. ST" name="SEI_BASECOFINSST" value={itemModal.SEI_BASECOFINSST} readOnly disabled/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR COFINS ST" name="SEI_VALORCOFINSST" value={itemModal.SEI_VALORCOFINSST} readOnly disabled/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. COFINS ST" name="SEI_ALIQCOFINSST" value={itemModal.SEI_ALIQCOFINSST} set={setItemModal} minDigits={2} maxDigits={2} readOnly={disableFields} disabled={disableFields}/>
                        </div>
                    </PettTabPanel>
                    <PettTabPanel header="ISS">
                        <div className="row g-1">
                            <PettFieldLoc size="col-lg-2 col-md-2 col-sm-12" label="TIPO SERVIÇO" name="SEI_TIPOISS" value={itemModal.SEI_TIPOISS} set={setItemModal} onClick={() => setShowIssLoc(true)} onBlur={(e) => localizar(ISS, e.target.value, setItemModal, mapaIss)} mask="999999" readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldText size="col-lg-4 col-md-4 col-sm-12" label="DESCRIÇÃO TIPO SERVIÇO" name="ISS_DESCRICAO" value={itemModal.ISS_DESCRICAO} readOnly disabled/>
                            <PettFieldDrop size="col-lg-6 col-md-6 col-sm-12" label="INDICADOR ISS" name="SEI_INDICADORISS" value={itemModal.SEI_INDICADORISS} set={setItemModal} options={selectIndicadorIss} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldDrop size="col-lg-2 col-md-3 col-sm-4" label="INCENTIVO FISCAL" name="SEI_INCENTIVOISS" value={itemModal.SEI_INCENTIVOISS} set={setItemModal} options={selectSimNao} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. ISS" name="SEI_ALIQISS" value={itemModal.SEI_ALIQISS} set={setItemModal} minDigits={2} maxDigits={2} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="BASE CALC." name="SEI_BASEISS" value={itemModal.SEI_BASEISS} readOnly disabled/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR ISS" name="SEI_VALORISS" value={itemModal.SEI_VALORISS} readOnly disabled/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR DEDUÇÃO" name="SEI_VALORISSDEDUCAO" value={itemModal.SEI_VALORISSDEDUCAO} set={setItemModal} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR RETENÇÃO" name="SEI_VALORISSRETENCAO" value={itemModal.SEI_VALORISSRETENCAO} set={setItemModal} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR OUTROS" name="SEI_VALORISSOUTROS" value={itemModal.SEI_VALORISSOUTROS} set={setItemModal} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR DESC. COND." name="SEI_VALORISSDESCCOND" value={itemModal.SEI_VALORISSDESCCOND} set={setItemModal} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR DESC. INCOND." name="SEI_VALORISSDESCINCOND" value={itemModal.SEI_VALORISSDESCINCOND} set={setItemModal} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldLoc size="col-lg-2 col-md-3 col-sm-4" label="CIDADE FG" name="SEI_CIDADEISS" value={itemModal.SEI_CIDADEISS} set={setItemModal} onClick={() => setShowCidadesLoc(true)} readOnly disabled={disableFields}/>
                            <PettFieldLoc size="col-lg-2 col-md-3 col-sm-4" label="PAÍS FG" name="SEI_PAISISS" value={itemModal.SEI_PAISISS} set={setItemModal} onClick={() => setShowPaisesLoc(true)} readOnly disabled={disableFields}/>
                            <PettFieldText size="col-lg-2 col-md-3 col-sm-4" label="CÓD. SERVIÇO MUNICÍPIO" name="SEI_SERVICOISS" value={itemModal.SEI_SERVICOISS} set={setItemModal} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldText size="col-lg-2 col-md-3 col-sm-4" label="NÚM. PROCESSO" name="SEI_PROCESSOISS" value={itemModal.SEI_PROCESSOISS} set={setItemModal} readOnly={disableFields} disabled={disableFields}/>
                        </div>
                    </PettTabPanel>
                    <PettTabPanel header="IBS/CBS">
                        <PettIf condicional={!disableFields}>
                            <div className="mb-2">
                                <PettButton caption="Aplicar outra regra fiscal" icone="search" click={() => setShowRegrasFiscaisLoc(true)}/>
                            </div>
                        </PettIf>
                        <div className="row g-1 mb-1">
                            <PettFieldText size="col-lg-2 col-md-3 col-sm-4" label="CLASS. TRIBUTÁRIA" name="SEI_CLASSTRIBIBSCBS" value={itemModal.SEI_CLASSTRIBIBSCBS} set={setItemModal} keyfilter="int" readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldText size="col-lg-2 col-md-3 col-sm-4" label="CRÉD. PRES. IBS" name="SEI_IBSCREDITOPRES" value={itemModal.SEI_IBSCREDITOPRES} set={setItemModal} keyfilter="int" readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldText size="col-lg-2 col-md-3 col-sm-4" label="CRÉD. PRES. CBS" name="SEI_CBSCREDITOPRES" value={itemModal.SEI_CBSCREDITOPRES} set={setItemModal} keyfilter="int" readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="BASE IBS/CBS" name="SEI_BASEIBSCBS" value={itemModal.SEI_BASEIBSCBS} readOnly disabled/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR TOTAL IBS" name="SEI_VALORIBS" value={itemModal.SEI_VALORIBS} readOnly disabled/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR CBS" name="SEI_VALORCBS" value={itemModal.SEI_VALORCBS} readOnly disabled/>
                        </div>
                        <div className="row g-1 mb-1">
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. IBS MUN." name="SEI_ALIQIBSMUN" value={itemModal.SEI_ALIQIBSMUN} set={setItemModal} minDigits={2} maxDigits={4} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. IBS MUN. DIF." name="SEI_ALIQIBSMUNDIF" value={itemModal.SEI_ALIQIBSMUNDIF} set={setItemModal} minDigits={2} maxDigits={4} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. IBS MUN. RED." name="SEI_ALIQIBSMUNRED" value={itemModal.SEI_ALIQIBSMUNRED} set={setItemModal} minDigits={2} maxDigits={4} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. IBS MUN. EFET." name="SEI_ALIQIBSMUNEFE" value={itemModal.SEI_ALIQIBSMUNEFE} minDigits={2} maxDigits={4} readOnly disabled/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR IBS MUN. DEV." name="SEI_VALORIBSMUNDEV" value={itemModal.SEI_VALORIBSMUNDEV} set={setItemModal} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR IBS MUN." name="SEI_VALORIBSMUN" value={itemModal.SEI_VALORIBSMUN} readOnly disabled/>
                        </div>
                        <div className="row g-1 mb-1">
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. IBS UF" name="SEI_ALIQIBSUF" value={itemModal.SEI_ALIQIBSUF} set={setItemModal} minDigits={2} maxDigits={4} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. IBS UF DIF." name="SEI_ALIQIBSUFDIF" value={itemModal.SEI_ALIQIBSUFDIF} set={setItemModal} minDigits={2} maxDigits={4} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. IBS UF RED." name="SEI_ALIQIBSUFRED" value={itemModal.SEI_ALIQIBSUFRED} set={setItemModal} minDigits={2} maxDigits={4} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. IBS UF EFET." name="SEI_ALIQIBSUFEFE" value={itemModal.SEI_ALIQIBSUFEFE} minDigits={2} maxDigits={4} readOnly disabled/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR IBS UF DEV." name="SEI_VALORIBSUFDEV" value={itemModal.SEI_VALORIBSUFDEV} set={setItemModal} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR IBS UF" name="SEI_VALORIBSUF" value={itemModal.SEI_VALORIBSUF} readOnly disabled/>
                        </div>
                        <div className="row g-1 mb-1">
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. CBS" name="SEI_ALIQCBS" value={itemModal.SEI_ALIQCBS} set={setItemModal} minDigits={2} maxDigits={4} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. CBS DIF." name="SEI_ALIQCBSDIF" value={itemModal.SEI_ALIQCBSDIF} set={setItemModal} minDigits={2} maxDigits={4} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. CBS RED." name="SEI_ALIQCBSRED" value={itemModal.SEI_ALIQCBSRED} set={setItemModal} minDigits={2} maxDigits={4} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. CBS EFET." name="SEI_ALIQCBSEFE" value={itemModal.SEI_ALIQCBSEFE} minDigits={2} maxDigits={4} readOnly disabled/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR CBS DEV." name="SEI_VALORCBSDEV" value={itemModal.SEI_VALORCBSDEV} set={setItemModal} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR CBS DIF." name="SEI_VALORCBSDIF" value={itemModal.SEI_VALORCBSDIF} readOnly disabled/>
                        </div>
                        <div className="row g-1">
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. IBS CRÉD. PRES." name="SEI_ALIQIBSCREDPRES" value={itemModal.SEI_ALIQIBSCREDPRES} set={setItemModal} minDigits={2} maxDigits={4} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR IBS CRÉD. PRES." name="SEI_VALORIBSCREDPRES" value={itemModal.SEI_VALORIBSCREDPRES} set={setItemModal} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="IBS CRÉD. PRES. SUSP." name="SEI_VALORIBSCREDPRESSUS" value={itemModal.SEI_VALORIBSCREDPRESSUS} set={setItemModal} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. CBS CRÉD. PRES." name="SEI_ALIQCBSCREDPRES" value={itemModal.SEI_ALIQCBSCREDPRES} set={setItemModal} minDigits={2} maxDigits={4} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR CBS CRÉD. PRES." name="SEI_VALORCBSCREDPRES" value={itemModal.SEI_VALORCBSCREDPRES} set={setItemModal} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="CBS CRÉD. PRES. SUSP." name="SEI_VALORCBSCREDPRESSUS" value={itemModal.SEI_VALORCBSCREDPRESSUS} set={setItemModal} readOnly={disableFields} disabled={disableFields}/>
                        </div>
                    </PettTabPanel>
                    <PettTabPanel header="IS">
                        <div className="row g-1">
                            <PettFieldText size="col-lg-2 col-md-3 col-sm-4" label="CLASS. TRIBUTÁRIA IS" name="SEI_CLASSTRIBIS" value={itemModal.SEI_CLASSTRIBIS} set={setItemModal} keyfilter="int" readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="BASE IS" name="SEI_BASEIS" value={itemModal.SEI_BASEIS} readOnly disabled/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. IS" name="SEI_ALIQIS" value={itemModal.SEI_ALIQIS} set={setItemModal} minDigits={2} maxDigits={4} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. IS ESPECÍFICA" name="SEI_ALIQISESP" value={itemModal.SEI_ALIQISESP} set={setItemModal} minDigits={2} maxDigits={4} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR IS" name="SEI_VALORIS" value={itemModal.SEI_VALORIS} readOnly disabled/>
                        </div>
                    </PettTabPanel>
                    <PettTabPanel header="Informações Adicionais">
                        <div className="row g-1">
                            <PettFieldTextArea size="col-12" label="INFORMAÇÕES ADICIONAIS" name="SEI_INFOADICIONAL" value={itemModal.SEI_INFOADICIONAL} set={setItemModal} readOnly={disableFields} disabled={disableFields}/>
                        </div>
                    </PettTabPanel>
                </PettTab>

                <PettModal.Footer>
                    <div className="w-100 d-flex justify-content-end">
                        <PettIf condicional={podeAlterar}>
                            <PettButton caption="Salvar" icone="checkmark" click={() => salvar()} className="me-1"/>
                            <PettButton caption="Cancelar" icone="cancel" click={hCancelar} className="me-1"/>
                            <PettIf condicional={itemModal.SEI_CODIGO !== ''}>
                                <PettButton caption="Excluir Item" icone="minus" click={hExcluir} className="ms-auto"/>
                            </PettIf>
                        </PettIf>
                        <PettIf condicional={!podeAlterar}>
                            <PettButton caption="Fechar" icone="cancel" click={hCancelar}/>
                        </PettIf>
                    </div>
                </PettModal.Footer>
            </PettModal>
            <AlmoxarifadosLoc showModal={showAlmoxarifadosLoc} onCloseModal={(data) => { selecionar(data, setItemModal, mapaAlmoxarifados); setShowAlmoxarifadosLoc(false); }}/>
            <BeneficiosLoc showModal={showBeneficiosLoc} onCloseModal={(data) => { selecionar(data, setItemModal, mapaBeneficios); setShowBeneficiosLoc(false); }}/>
            <CidadesLoc showModal={showCidadesLoc} onCloseModal={(data) => { selecionar(data, setItemModal, mapaCidades); setShowCidadesLoc(false); }}/>
            <ClassFiscalLoc showModal={showClassFiscalLoc} onCloseModal={(data) => { selecionar(data, setItemModal, mapaClassFiscal); setShowClassFiscalLoc(false); }}/>
            <IcmsLoc showModal={showIcmsLoc} onCloseModal={(data) => { selecionar(data, setItemModal, mapaIcms); setShowIcmsLoc(false); }}/>
            <IpiLoc showModal={showIpiLoc} onCloseModal={(data) => { selecionar(data, setItemModal, mapaIpi); setShowIpiLoc(false); }}/>
            <IssLoc showModal={showIssLoc} onCloseModal={(data) => { selecionar(data, setItemModal, mapaIss); setShowIssLoc(false); }}/>
            <NaturezasLoc showModal={showNaturezasLoc} onCloseModal={(data) => { selecionar(data, setItemModal, mapaNaturezas); setShowNaturezasLoc(false); }}/>
            <PaisesLoc showModal={showPaisesLoc} onCloseModal={(data) => { selecionar(data, setItemModal, mapaPaises); setShowPaisesLoc(false); }}/>
            <PisCofinsLoc showModal={showPisLoc} onCloseModal={(data) => { selecionar(data, setItemModal, mapaPis); setShowPisLoc(false); }}/>
            <PisCofinsLoc showModal={showCofinsLoc} onCloseModal={(data) => { selecionar(data, setItemModal, mapaCofins); setShowCofinsLoc(false); }}/>
            <ProdutosLoc showModal={showProdutosLoc} onCloseModal={produtosLocClose}/>
            <PettIf condicional={showRegrasFiscaisLoc}>
                <RegrasFiscaisLoc showModal={showRegrasFiscaisLoc} onCloseModal={regrasFiscaisLocClose}/>
            </PettIf>
        </PettIf>
    </>
}

export default ServicosItens;
