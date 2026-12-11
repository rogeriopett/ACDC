//Atualizacoes:
//2026.12.08 - Criado: as telas do menu Atualizar do FormProdutos do Firenet (ops atz* de firenet/produtos): desconto maximo
//             (FormProdutosDescontoMaximo), reajuste (FormProdutosPrecosReajustar), estoque minimo e maximo (FormProdutosEstoqueMinMax),
//             estoque atual (FormProdutosEstoqueAtual, pela op inserir de firenet/estoque), preco de venda (FormProdutosPrecos), outros
//             campos (FormProdutosAtualizar + FormProdutosAtualizarGrid) e tabela de precos (FormProdutosTabPreco).
//2026.12.08 - Campos decimais editaveis com minDigits igual ao maxDigits: com o min menor, o PettFieldFloat nao deixava digitar o zero final (10,00).
import { useContext, useEffect, useState } from 'react';

import { PettButton } from 'pett-componentes';
import { PettColumn } from 'pett-componentes';
import { PettFieldCheck } from 'pett-componentes';
import { PettFieldDate } from 'pett-componentes';
import { PettFieldDrop } from 'pett-componentes';
import { PettFieldFloat } from 'pett-componentes';
import { PettFieldLoc } from 'pett-componentes';
import { PettFieldMoney } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettGrid } from 'pett-componentes';
import { PettIf } from 'pett-componentes';
import { PettMensagem } from 'pett-componentes';
import { PettModal } from 'pett-componentes';

import Api from '../../Api';
import { AuthContext } from '../../Contextos/Auth';
import { useLocalizar, ALMOXARIFADOS, CLASSFISCAL, FAMILIAS, FORNECEDORES, GRUPOS, ICMS, IPI, ISS, MARCAS, NATUREZAS, PISCOFINS, UNIDADES, VENDEDORES } from '../../Hooks/useLocalizar';
import { useVendedorUsuario } from '../../Hooks/useVendedorUsuario';
import AlmoxarifadosLoc from '../../Componentes/Localizadores/AlmoxarifadosLoc';
import BeneficiosLoc from '../../Componentes/Localizadores/BeneficiosLoc';
import ClassFiscalLoc from '../../Componentes/Localizadores/ClassFiscalLoc';
import FamiliasLoc from '../../Componentes/Localizadores/FamiliasLoc';
import FornecedoresLoc from '../../Componentes/Localizadores/FornecedoresLoc';
import GruposLoc from '../../Componentes/Localizadores/GruposLoc';
import IcmsLoc from '../../Componentes/Localizadores/IcmsLoc';
import IpiLoc from '../../Componentes/Localizadores/IpiLoc';
import IssLoc from '../../Componentes/Localizadores/IssLoc';
import MarcasLoc from '../../Componentes/Localizadores/MarcasLoc';
import MarkupsLoc from '../../Componentes/Localizadores/MarkupsLoc';
import NaturezasLoc from '../../Componentes/Localizadores/NaturezasLoc';
import PisCofinsLoc from '../../Componentes/Localizadores/PisCofinsLoc';
import UnidadesLoc from '../../Componentes/Localizadores/UnidadesLoc';
import VendedoresLoc from '../../Componentes/Localizadores/VendedoresLoc';
import { selectSimNao } from '../../Combox';
import { formatarDataFb, primeiroDiaMes, tratarCatch, ultimoDiaMes } from '../../Funcoes';

const opcoes = (lista) => lista.map((item) => ({ value: item, label: item }));
const selectEscopo = [ { value: 'TODOS', label: 'TODOS OS PRODUTOS' }, { value: 'GRUPO', label: 'UM GRUPO' }, { value: 'FAMILIA', label: 'UMA FAMÍLIA' } ];
const selectTributo = opcoes(['FF', 'II', 'NN', 'FS', 'IS', 'NS']);
const selectTipoItem = opcoes(['TODOS', '00 - MERCADORIA PARA REVENDA', '01 - MATERIA-PRIMA', '02 - EMBALAGEM', '03 - PRODUTO EM PROCESSO',
    '04 - PRODUTO ACABADO', '05 - SUBPRODUTO', '06 - PRODUTO INTERMEDIARIO', '07 - MATERIAL DE USO E CONSUMO', '08 - ATIVO IMOBILIZADO',
    '09 - SERVICOS', '10 - OUTROS INSUMOS', '99 - OUTROS']);
const selectTransacao = [ { value: 'E', label: 'ENTRADA' }, { value: 'S', label: 'SAÍDA' } ];

const mapaGrupo       = { GRUPO: 'GRU_CODIGO', GRU_DESCRICAO: 'GRU_DESCRICAO' };
const mapaFamilia     = { FAMILIA: 'FAM_CODIGO', FAM_DESCRICAO: 'FAM_DESCRICAO' };
const mapaMarca       = { MARCA: 'MAR_CODIGO', MAR_DESCRICAO: 'MAR_DESCRICAO' };
const mapaFornecedor  = { FORNECEDOR: 'FOR_CODIGO', FOR_NOME: 'FOR_NOME' };
const mapaAlmox       = { ALMOXARIFADO: 'ALM_CODIGO', ALM_DESCRICAO: 'ALM_DESCRICAO' };
const mapaVendedor    = { VENDEDOR: 'VEN_CODIGO', VEN_NOME: 'VEN_NOME' };
const mapaNaturezas   = { CFOP: 'NAT_CODIGO', NAT_DESCRICAO: 'NAT_DESCRICAO' };
const mapaClassFiscal = { CLASSFISCAL: 'CLF_CODIGO', CLF_DESCRICAO: 'CLF_DESCRICAO', EXCECAO: 'CLF_EXCECAO' };
const mapaIcms        = { CSTICMS: 'ICM_CODIGO', ICM_DESCRICAO: 'ICM_DESCRICAO' };
const mapaIpi         = { CSTIPI: 'IPI_CODIGO', IPI_DESCRICAO: 'IPI_DESCRICAO' };
const mapaPis         = { CSTPIS: 'PIS_CODIGO', PIS_DESCRICAO: 'PIS_DESCRICAO' };
const mapaCofins      = { CSTCOFINS: 'PIS_CODIGO', COF_DESCRICAO: 'PIS_DESCRICAO' };
const mapaUnidades    = { UNIDADE: 'UNI_CODIGO', UNI_DESCRICAO: 'UNI_DESCRICAO' };
const mapaIss         = { TIPOISS: 'ISS_CODIGO', ISS_DESCRICAO: 'ISS_DESCRICAO' };
const mapaBeneficio   = { BENEFICIO: 'BEN_CODIGO' };

// os campos do CheckListBox1 do FormProdutosAtualizar, na mesma ordem.
const CAMPOS_OUTROS = ['ALIQCOFINS', 'ALIQICMS', 'ALIQICMSST', 'ALIQIPI', 'ALIQISS', 'ALIQPIS', 'BENEFICIO', 'CEST', 'CFOP', 'CLASSFISCAL',
    'COMPOEBASEICMS', 'COMPOEBASEICMSST', 'CSTCOFINS', 'CSTICMS', 'CSTIPI', 'CSTPIS', 'TIPOISS', 'TRIBUTO', 'UNIDADE'];

const filtrosVazios = () => ({ ESCOPO: 'TODOS', GRUPO: '', GRU_DESCRICAO: '', FAMILIA: '', FAM_DESCRICAO: '', MARCA: '', MAR_DESCRICAO: '',
    FORNECEDOR: '', FOR_NOME: '', TIPOITEM: 'TODOS', PERCENTUAL: '10' });

const outrosVazios = () => {
    const r = { EXCECAO: '', NAT_DESCRICAO: '', CLF_DESCRICAO: '', ICM_DESCRICAO: '', IPI_DESCRICAO: '', PIS_DESCRICAO: '', COF_DESCRICAO: '',
        UNI_DESCRICAO: '', ISS_DESCRICAO: '' };
    CAMPOS_OUTROS.forEach((c) => { r[c] = ''; r['M_' + c] = false; });
    r.COMPOEBASEICMS = 'S';
    r.COMPOEBASEICMSST = 'S';
    r.TRIBUTO = 'FF';
    return r;
};

// props: acao (descmax, reajuste, minmax, estoqueatual, precovenda, outroscampos, tabelaprecos; vazio = fechado), produto (o da tela),
// padroes (op parametros: PAR_ALMOXARIFADOPADRAO, ALM_DESCRICAO, PAR_USARMARKUP) e onCloseModal(atualizou).
function ProdutosAtualizar(props) {
    const { acao, produto, padroes = {}, onCloseModal } = props;
    const { logout, empresaSelecionada } = useContext(AuthContext);
    const { localizar, selecionar } = useLocalizar();
    const [ filtros, setFiltros ] = useState(filtrosVazios);
    const [ minmax, setMinmax ] = useState({});
    const [ grade, setGrade ] = useState([]);
    const [ estoque, setEstoque ] = useState({});
    const [ precos, setPrecos ] = useState({});
    const [ outros, setOutros ] = useState(outrosVazios);
    const [ previa, setPrevia ] = useState(null);
    const [ tabela, setTabela ] = useState({});
    const [ marcadas, setMarcadas ] = useState({});
    const [ gravando, setGravando ] = useState(false);
    const [ loc, setLoc ] = useState('');
    const { vendedor } = useVendedorUsuario();

    // valores iniciais de cada tela ao abrir.
    useEffect(() => {
        if (!acao) return;
        setFiltros(filtrosVazios());
        setGrade([]);
        setPrevia(null);
        setGravando(false);
        if (acao === 'minmax') setMinmax({ DATAINICIAL: formatarDataFb(primeiroDiaMes()), DATAFINAL: formatarDataFb(ultimoDiaMes()), PERCMIN: 20, PERCMAX: 20, MOVIMENTACAO: false });
        if (acao === 'estoqueatual') setEstoque({ TRANSACAO: 'E', QUANTIDADE: '', ALMOXARIFADO: String(padroes.PAR_ALMOXARIFADOPADRAO ?? ''), ALM_DESCRICAO: padroes.ALM_DESCRICAO ?? '',
            VENDEDOR: vendedor?.VEN_CODIGO ? String(vendedor.VEN_CODIGO) : '', VEN_NOME: vendedor?.VEN_NOME ?? '' });
        if (acao === 'precovenda') carregarPrecos();
        if (acao === 'outroscampos') setOutros(outrosVazios());
        if (acao === 'tabelaprecos') carregarTabela();
        //eslint-disable-next-line
    }, [acao]);

    async function chamar(op, campos, endpoint = 'firenet/produtos') {
        const formData = new FormData();
        formData.set('op', op);
        formData.set('empresa', empresaSelecionada.value);
        Object.entries(campos).forEach(([ campo, valor ]) => formData.set(campo, valor ?? ''));
        const response = await Api.post(endpoint, formData);
        if (response.data.erro === 'S') throw response;
        return response.data.msg;
    }

    // grava com a mensagem de processando e fecha a tela no sucesso.
    async function gravar(op, campos, rotulo, endpoint) {
        setGravando(true);
        PettMensagem.carregando('Processando...', 'Atualizando...');
        try {
            const msg = await chamar(op, campos, endpoint);
            PettMensagem.fechar();
            PettMensagem.sucesso('Yessss!', typeof msg === 'string' ? msg : 'Atualização OK.');
            onCloseModal(true);
        } catch (error) {
            PettMensagem.fechar();
            tratarCatch('ProdutosAtualizar ' + rotulo, error, logout);
        }
        setGravando(false);
    }

    const fechar = () => { if (!gravando) onCloseModal(false); };
    const fecharLoc = (data, set, mapa) => { selecionar(data, set, mapa); setLoc(''); };

    // ###### DESCONTO MAXIMO E REAJUSTE (todos, grupo ou familia) ######
    function camposEscopo() {
        if (filtros.ESCOPO === 'GRUPO' && !filtros.GRU_DESCRICAO) { PettMensagem.aviso('Ooops!', 'Informe o grupo desejado.'); return null; }
        if (filtros.ESCOPO === 'FAMILIA' && !filtros.FAM_DESCRICAO) { PettMensagem.aviso('Ooops!', 'Informe a família desejada.'); return null; }
        return { ESCOPO: filtros.ESCOPO, GRUPO: filtros.GRUPO, FAMILIA: filtros.FAMILIA, PERCENTUAL: filtros.PERCENTUAL };
    }
    const alvo = () => (filtros.ESCOPO === 'GRUPO' ? 'do grupo ' + filtros.GRU_DESCRICAO : (filtros.ESCOPO === 'FAMILIA' ? 'da família ' + filtros.FAM_DESCRICAO : 'de todos os produtos'));

    async function atualizarDescMax() {
        const campos = camposEscopo();
        if (!campos) return;
        if (await PettMensagem.confirmar('Desconto máximo', 'Atualizar o campo "Desc. Máximo %" ' + alvo() + ' para ' + filtros.PERCENTUAL + '%?'))
            gravar('atzdescmax', campos, 'atzdescmax');
    }

    async function atualizarReajuste() {
        const campos = camposEscopo();
        if (!campos) return;
        if (await PettMensagem.confirmar('Reajuste de preços', 'Atualizar os preços de venda ' + alvo() + ' em ' + filtros.PERCENTUAL + '%? Esta ação é irreversível!'))
            gravar('atzreajuste', campos, 'atzreajuste');
    }

    const blocoEscopo = (rotuloPercentual) => <>
        <div className="row g-1 mb-1">
            <PettFieldDrop size="col-md-6 col-12" label="ATUALIZAR" name="ESCOPO" value={filtros.ESCOPO} set={setFiltros} options={selectEscopo}/>
            <PettFieldText size="col-md-6 col-12" inputClass="text-end" label={rotuloPercentual} name="PERCENTUAL" value={filtros.PERCENTUAL} set={setFiltros}/>
        </div>
        <div className="row g-1 mb-1">
            <PettFieldLoc size="col-4" label="GRUPO" name="GRUPO" value={filtros.GRUPO} set={setFiltros} keyfilter="int" onClick={() => setLoc('grupo')}
                onBlur={(e) => localizar(GRUPOS, e.target.value, setFiltros, mapaGrupo)} readOnly={filtros.ESCOPO !== 'GRUPO'} disabled={filtros.ESCOPO !== 'GRUPO'}/>
            <PettFieldText size="col-8" label="DESCRIÇÃO GRUPO" name="GRU_DESCRICAO" value={filtros.GRU_DESCRICAO} readOnly disabled/>
        </div>
        <div className="row g-1 mb-1">
            <PettFieldLoc size="col-4" label="FAMÍLIA" name="FAMILIA" value={filtros.FAMILIA} set={setFiltros} keyfilter="int" onClick={() => setLoc('familia')}
                onBlur={(e) => localizar(FAMILIAS, e.target.value, setFiltros, mapaFamilia)} readOnly={filtros.ESCOPO !== 'FAMILIA'} disabled={filtros.ESCOPO !== 'FAMILIA'}/>
            <PettFieldText size="col-8" label="DESCRIÇÃO FAMÍLIA" name="FAM_DESCRICAO" value={filtros.FAM_DESCRICAO} readOnly disabled/>
        </div>
    </>;

    // ###### ESTOQUE MINIMO E MAXIMO ######
    async function analisarMinMax() {
        if (!(await PettMensagem.confirmar('Estoque mínimo e máximo', 'Esta ação pode levar algum tempo. Deseja continuar?'))) return;
        setGravando(true);
        PettMensagem.carregando('Processando...', 'Analisando as vendas...');
        try {
            const lista = await chamar('atzminmax', { ANALISAR: 'S', DATAINICIAL: formatarDataFb(minmax.DATAINICIAL), DATAFINAL: formatarDataFb(minmax.DATAFINAL),
                PERCMIN: minmax.PERCMIN, PERCMAX: minmax.PERCMAX, FAMILIA: filtros.FAM_DESCRICAO ? filtros.FAMILIA : '',
                GRUPO: filtros.GRU_DESCRICAO ? filtros.GRUPO : '', MOVIMENTACAO: minmax.MOVIMENTACAO ? 'S' : 'N' });
            PettMensagem.fechar();
            setGrade(lista ?? []);
            if (!lista?.length) PettMensagem.aviso('Análise concluída', 'Nenhum produto encontrado no período.');
        } catch (error) {
            PettMensagem.fechar();
            tratarCatch('ProdutosAtualizar atzminmax analisar', error, logout);
        }
        setGravando(false);
    }

    async function aplicarMinMax() {
        if (grade.length === 0) { PettMensagem.aviso('Ooops!', 'Não há nenhum registro para ser aplicado as alterações.'); return; }
        if (await PettMensagem.confirmar('Estoque mínimo e máximo', 'Aplicar os valores em ' + grade.length + ' produto(s)?'))
            gravar('atzminmax', { ITENS: JSON.stringify(grade.map((g) => ({ PRO_CODIGO: g.PRO_CODIGO, MIN: g.MIN, MAX: g.MAX }))) }, 'atzminmax aplicar');
    }

    // ###### ESTOQUE ATUAL (lancamento de ajuste, op inserir de firenet/estoque) ######
    async function lancarEstoque() {
        const qtde = Number(String(estoque.QUANTIDADE).replace(',', '.'));
        if (!(qtde > 0)) { PettMensagem.aviso('Ooops!', 'Informe a quantidade.'); return; }
        if (!estoque.ALM_DESCRICAO) { PettMensagem.aviso('Ooops!', 'Informe o almoxarifado.'); return; }
        if (!estoque.VEN_NOME) { PettMensagem.aviso('Ooops!', 'Informe o vendedor.'); return; }
        const tipo = estoque.TRANSACAO === 'E' ? 'entrada' : 'saída';
        if (!(await PettMensagem.confirmar('Estoque atual', 'Confirma a ' + tipo + ' de mais ' + estoque.QUANTIDADE + ' neste produto?'))) return;
        gravar('inserir', { EST_PRODUTO: produto.PRO_CODIGO, EST_ALMOXARIFADO: estoque.ALMOXARIFADO, EST_TRANSACAO: estoque.TRANSACAO,
            EST_QUANTIDADE: qtde, EST_VENDEDOR: estoque.VENDEDOR, EST_DATA: formatarDataFb(new Date()),
            EST_DESCRICAO: 'LANCAMENTO DE AJUSTE DE ESTOQUE VIA CADASTRO DE PRODUTO.', EST_CLIENTE: '0', EST_FORNECEDOR: '0', EST_VALORUNIT: '0',
            EST_NUMDOCTO: '', EST_TIPODOCTO: '', EST_OBSERVACOES: '' }, 'estoque inserir', 'firenet/estoque');
    }

    // ###### PRECO DE VENDA DO PRODUTO (FormProdutosPrecos) ######
    function carregarPrecos() {
        const p = { PRO_PRECOCUSTO: produto.PRO_PRECOCUSTO ?? 0, PRO_PRECOCUSTOCOMP: produto.PRO_PRECOCUSTOCOMP ?? 0, PRO_MARGEM: produto.PRO_MARGEM ?? 0,
            PRO_PRECOVENDA: produto.PRO_PRECOVENDA ?? 0, PRO_MARKUPCODIGO: String(produto.PRO_MARKUPCODIGO ?? '0'), PRO_MARKUP: produto.PRO_MARKUP ?? 1,
            PRO_ATUALIZATABELA: produto.PRO_ATUALIZATABELA || 'S' };
        for (let n = 1; n <= 6; n++) {
            p['PRO_TABPRECO' + n] = produto['PRO_TABPRECO' + n] ?? '';
            p['PRO_MARGEM' + n] = produto['PRO_MARGEM' + n] ?? 0;
            p['PRO_PRECO' + n] = produto['PRO_PRECO' + n] ?? 0;
        }
        setPrecos(p);
    }

    const camposPrecos = (p, origem, simular) => {
        const c = { PRO_CODIGO: produto.PRO_CODIGO, SIMULAR: simular ? 'S' : 'N', ORIGEM: origem, PRO_PRECOCUSTO: p.PRO_PRECOCUSTO, PRO_MARGEM: p.PRO_MARGEM,
            PRO_PRECOVENDA: p.PRO_PRECOVENDA, PRO_MARKUPCODIGO: p.PRO_MARKUPCODIGO, PRO_ATUALIZATABELA: p.PRO_ATUALIZATABELA };
        for (let n = 1; n <= 6; n++) { c['PRO_TABPRECO' + n] = p['PRO_TABPRECO' + n]; c['PRO_MARGEM' + n] = p['PRO_MARGEM' + n]; }
        return c;
    };

    // CalcularPrecos do Firenet, feito pelo Phill (SIMULAR=S), ao sair de custo, margem, preco ou das margens das tabelas.
    async function recalcular(origem, alterado = {}) {
        const p = { ...precos, ...alterado };
        try {
            const calc = await chamar('atzprecovenda', camposPrecos(p, origem, true));
            setPrecos({ ...p, ...calc });
        } catch (error) {
            tratarCatch('ProdutosAtualizar atzprecovenda simular', error, logout);
        }
    }

    async function salvarPrecos() {
        if (await PettMensagem.confirmar('Preço de venda', 'Tem certeza de que deseja atualizar os preços de venda deste produto?'))
            gravar('atzprecovenda', camposPrecos(precos, 'MARGEM', false), 'atzprecovenda');
    }

    const usarMarkup = padroes.PAR_USARMARKUP === 'S';

    // ###### OUTROS CAMPOS (FormProdutosAtualizar) ######
    const marcadosOutros = () => CAMPOS_OUTROS.filter((c) => outros['M_' + c]);

    async function previaOutros() {
        const marcados = marcadosOutros();
        if (marcados.length === 0) { PettMensagem.aviso('Ooops!', 'Você deve selecionar os campos que quer atualizar.'); return; }
        if (marcados.some((c) => String(outros[c] ?? '').trim() === '')) {
            PettMensagem.aviso('Ooops!', 'Você selecionou campos mas não informou um valor para eles. Confira os campos informados.');
            return;
        }
        try {
            setPrevia(await chamar('atzoutroscampos', { ...filtrosOutros(), PREVIA: 'S' }) ?? []);
        } catch (error) {
            tratarCatch('ProdutosAtualizar atzoutroscampos previa', error, logout);
        }
    }

    const filtrosOutros = () => ({ FAMILIA: filtros.FAM_DESCRICAO ? filtros.FAMILIA : '', GRUPO: filtros.GRU_DESCRICAO ? filtros.GRUPO : '',
        MARCA: filtros.MAR_DESCRICAO ? filtros.MARCA : '', FORNECEDOR: filtros.FOR_NOME ? filtros.FORNECEDOR : '', TIPOITEM: filtros.TIPOITEM });

    async function gravarOutros() {
        const marcados = marcadosOutros();
        if (!(await PettMensagem.confirmar('Atualizar outros campos', 'Confirma a alteração dos campos marcados em ' + (previa?.length ?? 0) + ' produto(s)?'))) return;
        const campos = { ...filtrosOutros(), CAMPOS: marcados.join(','), EXCECAO: outros.EXCECAO || '0' };
        marcados.forEach((c) => { campos[c] = outros[c]; });
        gravar('atzoutroscampos', campos, 'atzoutroscampos');
    }

    const linhaOutro = (c, rotulo, campo) => (
        <div className="col-lg-6 col-12" key={c}>
            <div className="row g-1 align-items-end">
                <PettFieldCheck size="col-auto" name={'M_' + c} value={!!outros['M_' + c]} set={setOutros} disabled={gravando}/>
                <div className="col"><div className="row g-1">{campo(!outros['M_' + c] || gravando, rotulo.toUpperCase())}</div></div>
            </div>
        </div>
    );
    const aliquota = (c) => (off, rotulo) => <PettFieldFloat size="col-12" label={rotulo + ' (%)'} name={c} value={outros[c]} set={setOutros} minDigits={2} maxDigits={2} readOnly={off} disabled={off}/>;
    const comLoc = (c, descricao, tabela, mapa, abrir, extras = {}) => (off, rotulo) => <>
        <PettFieldLoc size="col-4" label={rotulo} name={c} value={outros[c]} set={setOutros} onClick={() => setLoc(abrir)}
            onBlur={tabela ? (e) => localizar(tabela, e.target.value, setOutros, mapa) : undefined} readOnly={off || !tabela} disabled={off} {...extras}/>
        <PettFieldText size="col-8" label="DESCRIÇÃO" name={descricao} value={outros[descricao] ?? ''} readOnly disabled/>
    </>;

    // ###### TABELA DE PRECOS (FormProdutosTabPreco) ######
    async function carregarTabela() {
        setMarcadas({ T1: true, T2: true, T3: true, T4: true, T5: true, T6: true });
        try {
            setTabela(await chamar('visualizar', { TAB_CODIGO: 1 }, 'firenet/tabelaprecos') ?? {});
        } catch (error) {
            tratarCatch('ProdutosAtualizar tabelaprecos', error, logout);
        }
    }

    async function atualizarTabela() {
        const tabelas = [1, 2, 3, 4, 5, 6].filter((n) => marcadas['T' + n]);
        if (tabelas.length === 0) { PettMensagem.aviso('Ooops!', 'Marque as tabelas que serão atualizadas.'); return; }
        if (await PettMensagem.confirmar('Tabela de preços', 'Isto irá atualizar as tabelas de preços de todos os produtos que estão marcados para atualizar. Confirma?'))
            gravar('atztabelaprecos', { TABELAS: tabelas.join(',') }, 'atztabelaprecos');
    }

    const rodape = (botoes) => (
        <PettModal.Footer>
            <div className="w-100 d-flex justify-content-end gap-1">
                {botoes}
                <PettButton caption="Fechar" icone="cancel" click={fechar} disabled={gravando}/>
            </div>
        </PettModal.Footer>
    );

    return <>
        {/* desconto maximo */}
        <PettModal show={acao === 'descmax'} title="Atualizar Desconto Máximo" size="md" fechar={false}>
            {blocoEscopo('DESCONTO MÁXIMO %')}
            {rodape(<PettButton caption="Atualizar" icone="checkmark" click={atualizarDescMax} disabled={gravando}/>)}
        </PettModal>

        {/* reajuste */}
        <PettModal show={acao === 'reajuste'} title="Atualizar Preço de Venda - Reajuste" size="md" fechar={false}>
            {blocoEscopo('REAJUSTE % (NEGATIVO REDUZ)')}
            <div className="small">O preço de venda e a margem são recalculados, e as tabelas 1 a 6 dos produtos marcados para usar a tabela padrão também.</div>
            {rodape(<PettButton caption="Reajustar" icone="checkmark" click={atualizarReajuste} disabled={gravando}/>)}
        </PettModal>

        {/* estoque minimo e maximo */}
        <PettModal show={acao === 'minmax'} title="Atualizar Estoque Mínimo e Máximo" size="xl" fechar={false}>
            <div className="row g-1 mb-1">
                <PettFieldDate size="col-lg-2 col-6" label="DATA INICIAL" name="DATAINICIAL" value={minmax.DATAINICIAL} set={setMinmax}/>
                <PettFieldDate size="col-lg-2 col-6" label="DATA FINAL" name="DATAFINAL" value={minmax.DATAFINAL} set={setMinmax}/>
                <PettFieldFloat size="col-lg-2 col-6" label="AJUSTE MÍNIMO %" name="PERCMIN" value={minmax.PERCMIN} set={setMinmax} minDigits={2} maxDigits={2}/>
                <PettFieldFloat size="col-lg-2 col-6" label="AJUSTE MÁXIMO %" name="PERCMAX" value={minmax.PERCMAX} set={setMinmax} minDigits={2} maxDigits={2}/>
                <PettFieldCheck size="col-lg-4 col-12" label="Calcular pela movimentação do estoque (saídas), não pelas vendas" name="MOVIMENTACAO" value={!!minmax.MOVIMENTACAO} set={setMinmax}/>
            </div>
            <div className="row g-1 mb-2">
                <PettFieldLoc size="col-lg-1 col-4" label="FAMÍLIA" name="FAMILIA" value={filtros.FAMILIA} set={setFiltros} keyfilter="int" onClick={() => setLoc('familia')} onBlur={(e) => localizar(FAMILIAS, e.target.value, setFiltros, mapaFamilia)}/>
                <PettFieldText size="col-lg-5 col-8" label="DESCRIÇÃO FAMÍLIA" name="FAM_DESCRICAO" value={filtros.FAM_DESCRICAO} readOnly disabled/>
                <PettFieldLoc size="col-lg-1 col-4" label="GRUPO" name="GRUPO" value={filtros.GRUPO} set={setFiltros} keyfilter="int" onClick={() => setLoc('grupo')} onBlur={(e) => localizar(GRUPOS, e.target.value, setFiltros, mapaGrupo)}/>
                <PettFieldText size="col-lg-5 col-8" label="DESCRIÇÃO GRUPO" name="GRU_DESCRICAO" value={filtros.GRU_DESCRICAO} readOnly disabled/>
            </div>
            <div className="small mb-1">Mínimo = média mensal menos o ajuste; máximo = média mensal mais o ajuste (no mínimo 1). Só produtos ativos.</div>
            <div style={{ maxHeight: '45vh', overflow: 'auto' }}>
                <PettGrid listagem={grade}>
                    <PettColumn field="PRO_CODIGO" header="Produto" align="right" alignHeader="right"></PettColumn>
                    <PettColumn field="PRO_NOME" header="Nome"></PettColumn>
                    <PettColumn field="QUANTIDADE" header="Quantidade" align="right" alignHeader="right"></PettColumn>
                    <PettColumn field="MESES" header="Meses" align="right" alignHeader="right"></PettColumn>
                    <PettColumn field="MEDIA" header="Média mensal" align="right" alignHeader="right"></PettColumn>
                    <PettColumn field="MIN" header="Estoque mín." align="right" alignHeader="right"></PettColumn>
                    <PettColumn field="MAX" header="Estoque máx." align="right" alignHeader="right"></PettColumn>
                </PettGrid>
            </div>
            {rodape(<>
                <PettButton caption="Analisar" icone="search" click={analisarMinMax} disabled={gravando}/>
                <PettButton caption="Aplicar Valores" icone="checkmark" click={aplicarMinMax} disabled={gravando || grade.length === 0}/>
            </>)}
        </PettModal>

        {/* estoque atual */}
        <PettModal show={acao === 'estoqueatual'} title="Atualizar Estoque Atual" size="md" fechar={false}>
            <div className="mb-2">Produto: <strong>{produto?.PRO_CODIGO} - {produto?.PRO_NOME}</strong> · Estoque atual: <strong>{produto?.PRO_ESTOQUEATUAL}</strong></div>
            <div className="row g-1 mb-1">
                <PettFieldDrop size="col-6" label="LANÇAMENTO" name="TRANSACAO" value={estoque.TRANSACAO} set={setEstoque} options={selectTransacao}/>
                <PettFieldFloat size="col-6" label="QUANTIDADE" name="QUANTIDADE" value={estoque.QUANTIDADE} set={setEstoque} minDigits={3} maxDigits={3}/>
            </div>
            <div className="row g-1 mb-1">
                <PettFieldLoc size="col-4" label="ALMOXARIFADO" name="ALMOXARIFADO" value={estoque.ALMOXARIFADO} set={setEstoque} keyfilter="int" onClick={() => setLoc('almoxarifado')} onBlur={(e) => localizar(ALMOXARIFADOS, e.target.value, setEstoque, mapaAlmox)}/>
                <PettFieldText size="col-8" label="DESCRIÇÃO ALMOXARIFADO" name="ALM_DESCRICAO" value={estoque.ALM_DESCRICAO} readOnly disabled/>
            </div>
            <div className="row g-1 mb-1">
                <PettFieldLoc size="col-4" label="VENDEDOR" name="VENDEDOR" value={estoque.VENDEDOR} set={setEstoque} keyfilter="int" onClick={() => setLoc('vendedor')} onBlur={(e) => localizar(VENDEDORES, e.target.value, setEstoque, mapaVendedor)}/>
                <PettFieldText size="col-8" label="NOME VENDEDOR" name="VEN_NOME" value={estoque.VEN_NOME} readOnly disabled/>
            </div>
            {rodape(<PettButton caption="Confirmar" icone="checkmark" click={lancarEstoque} disabled={gravando}/>)}
        </PettModal>

        {/* preco de venda */}
        <PettModal show={acao === 'precovenda'} title="Atualizar Preço de Venda" size="lg" fechar={false}>
            <div className="mb-2">Produto: <strong>{produto?.PRO_CODIGO} - {produto?.PRO_NOME}</strong></div>
            <div className="small mb-2">O cálculo do preço de venda está usando o método {usarMarkup ? 'CUSTO / MARKUP' : 'CUSTO + MARGEM'}.</div>
            <div className="row g-1 mb-1">
                <PettFieldMoney size="col-md-3 col-6" label="PREÇO CUSTO" name="PRO_PRECOCUSTO" value={precos.PRO_PRECOCUSTO} set={setPrecos} onBlur={() => recalcular('MARGEM')}/>
                <PettFieldMoney size="col-md-3 col-6" label="CUSTO COMPOSIÇÃO" name="PRO_PRECOCUSTOCOMP" value={precos.PRO_PRECOCUSTOCOMP} readOnly disabled/>
                <PettFieldFloat size="col-md-3 col-6" label="MARGEM %" name="PRO_MARGEM" value={precos.PRO_MARGEM} set={setPrecos} minDigits={2} maxDigits={2} readOnly={usarMarkup} disabled={usarMarkup} onBlur={() => recalcular('MARGEM')}/>
                <PettFieldMoney size="col-md-3 col-6" label="PREÇO VENDA" name="PRO_PRECOVENDA" value={precos.PRO_PRECOVENDA} set={setPrecos} readOnly={usarMarkup} disabled={usarMarkup} onBlur={() => recalcular('VENDA')}/>
            </div>
            <div className="row g-1 mb-2">
                <PettFieldLoc size="col-md-3 col-6" label="MARKUP" name="PRO_MARKUPCODIGO" value={precos.PRO_MARKUPCODIGO} set={setPrecos} onClick={() => setLoc('markup')} readOnly disabled={!usarMarkup}/>
                <PettFieldFloat size="col-md-3 col-6" label="ÍNDICE MARKUP" name="PRO_MARKUP" value={precos.PRO_MARKUP} readOnly disabled minDigits={2} maxDigits={4}/>
                <PettFieldDrop size="col-md-3 col-6" label="USAR TABELAS PADRÃO" name="PRO_ATUALIZATABELA" value={precos.PRO_ATUALIZATABELA} set={setPrecos} options={selectSimNao}/>
            </div>
            {[1, 2, 3, 4, 5, 6].map((n) => (
                <div className="row g-1 mb-1" key={n}>
                    <PettFieldText size="col-md-6 col-12" label={'TABELA ' + n} name={'PRO_TABPRECO' + n} value={precos['PRO_TABPRECO' + n]} set={setPrecos} length="20"/>
                    <PettFieldFloat size="col-md-3 col-6" label={'MARGEM ' + n + ' %'} name={'PRO_MARGEM' + n} value={precos['PRO_MARGEM' + n]} set={setPrecos} minDigits={2} maxDigits={2} onBlur={() => recalcular('MARGEM')}/>
                    <PettFieldMoney size="col-md-3 col-6" label={'PREÇO ' + n} name={'PRO_PRECO' + n} value={precos['PRO_PRECO' + n]} readOnly disabled/>
                </div>
            ))}
            {rodape(<PettButton caption="Salvar" icone="checkmark" click={salvarPrecos} disabled={gravando}/>)}
        </PettModal>

        {/* outros campos */}
        <PettModal show={acao === 'outroscampos'} title="Atualizar Outros Campos" size="xl" fechar={false}>
            <PettIf condicional={!previa}>
                <div className="fw-bold mb-1">Produtos que serão alterados</div>
                <div className="row g-1 mb-1">
                    <PettFieldLoc size="col-lg-1 col-4" label="FAMÍLIA" name="FAMILIA" value={filtros.FAMILIA} set={setFiltros} keyfilter="int" onClick={() => setLoc('familia')} onBlur={(e) => localizar(FAMILIAS, e.target.value, setFiltros, mapaFamilia)}/>
                    <PettFieldText size="col-lg-5 col-8" label="DESCRIÇÃO FAMÍLIA" name="FAM_DESCRICAO" value={filtros.FAM_DESCRICAO} readOnly disabled/>
                    <PettFieldLoc size="col-lg-1 col-4" label="GRUPO" name="GRUPO" value={filtros.GRUPO} set={setFiltros} keyfilter="int" onClick={() => setLoc('grupo')} onBlur={(e) => localizar(GRUPOS, e.target.value, setFiltros, mapaGrupo)}/>
                    <PettFieldText size="col-lg-5 col-8" label="DESCRIÇÃO GRUPO" name="GRU_DESCRICAO" value={filtros.GRU_DESCRICAO} readOnly disabled/>
                </div>
                <div className="row g-1 mb-3">
                    <PettFieldLoc size="col-lg-1 col-4" label="MARCA" name="MARCA" value={filtros.MARCA} set={setFiltros} keyfilter="int" onClick={() => setLoc('marca')} onBlur={(e) => localizar(MARCAS, e.target.value, setFiltros, mapaMarca)}/>
                    <PettFieldText size="col-lg-3 col-8" label="DESCRIÇÃO MARCA" name="MAR_DESCRICAO" value={filtros.MAR_DESCRICAO} readOnly disabled/>
                    <PettFieldLoc size="col-lg-1 col-4" label="FORNECEDOR" name="FORNECEDOR" value={filtros.FORNECEDOR} set={setFiltros} keyfilter="int" onClick={() => setLoc('fornecedor')} onBlur={(e) => localizar(FORNECEDORES, e.target.value, setFiltros, mapaFornecedor)}/>
                    <PettFieldText size="col-lg-3 col-8" label="NOME FORNECEDOR" name="FOR_NOME" value={filtros.FOR_NOME} readOnly disabled/>
                    <PettFieldDrop size="col-lg-4 col-12" label="TIPO DE ITEM" name="TIPOITEM" value={filtros.TIPOITEM} set={setFiltros} options={selectTipoItem}/>
                </div>
                <div className="fw-bold mb-1">Campos e valores novos</div>
                <div className="row g-2 mb-1">
                    {linhaOutro('ALIQCOFINS', 'Aliq. COFINS', aliquota('ALIQCOFINS'))}
                    {linhaOutro('ALIQICMS', 'Aliq. ICMS', aliquota('ALIQICMS'))}
                    {linhaOutro('ALIQICMSST', 'Aliq. ICMS ST', aliquota('ALIQICMSST'))}
                    {linhaOutro('ALIQIPI', 'Aliq. IPI', aliquota('ALIQIPI'))}
                    {linhaOutro('ALIQISS', 'Aliq. ISS', aliquota('ALIQISS'))}
                    {linhaOutro('ALIQPIS', 'Aliq. PIS', aliquota('ALIQPIS'))}
                    {linhaOutro('BENEFICIO', 'Benefício Fiscal', (off, rotulo) => <PettFieldLoc size="col-12" label={rotulo} name="BENEFICIO" value={outros.BENEFICIO} set={setOutros} onClick={() => setLoc('beneficio')} readOnly disabled={off}/>)}
                    {linhaOutro('CEST', 'CEST', (off, rotulo) => <PettFieldText size="col-12" label={rotulo} name="CEST" value={outros.CEST} set={setOutros} keyfilter="int" length="7" readOnly={off} disabled={off}/>)}
                    {linhaOutro('CFOP', 'CFOP', comLoc('CFOP', 'NAT_DESCRICAO', NATUREZAS, mapaNaturezas, 'naturezas'))}
                    {linhaOutro('CLASSFISCAL', 'Class. Fiscal', comLoc('CLASSFISCAL', 'CLF_DESCRICAO', CLASSFISCAL, mapaClassFiscal, 'classfiscal', { mask: '99999999' }))}
                    {linhaOutro('COMPOEBASEICMS', 'Compõe BC', (off, rotulo) => <PettFieldDrop size="col-12" label={rotulo} name="COMPOEBASEICMS" value={outros.COMPOEBASEICMS} set={setOutros} options={selectSimNao} readOnly={off} disabled={off}/>)}
                    {linhaOutro('COMPOEBASEICMSST', 'Compõe BC ST', (off, rotulo) => <PettFieldDrop size="col-12" label={rotulo} name="COMPOEBASEICMSST" value={outros.COMPOEBASEICMSST} set={setOutros} options={selectSimNao} readOnly={off} disabled={off}/>)}
                    {linhaOutro('CSTCOFINS', 'CST COFINS', comLoc('CSTCOFINS', 'COF_DESCRICAO', PISCOFINS, mapaCofins, 'cofins'))}
                    {linhaOutro('CSTICMS', 'CST ICMS', comLoc('CSTICMS', 'ICM_DESCRICAO', ICMS, mapaIcms, 'icms'))}
                    {linhaOutro('CSTIPI', 'CST IPI', comLoc('CSTIPI', 'IPI_DESCRICAO', IPI, mapaIpi, 'ipi'))}
                    {linhaOutro('CSTPIS', 'CST PIS', comLoc('CSTPIS', 'PIS_DESCRICAO', PISCOFINS, mapaPis, 'pis'))}
                    {linhaOutro('TIPOISS', 'Tipo Serviço', comLoc('TIPOISS', 'ISS_DESCRICAO', ISS, mapaIss, 'iss'))}
                    {linhaOutro('TRIBUTO', 'Tributo', (off, rotulo) => <PettFieldDrop size="col-12" label={rotulo} name="TRIBUTO" value={outros.TRIBUTO} set={setOutros} options={selectTributo} readOnly={off} disabled={off}/>)}
                    {linhaOutro('UNIDADE', 'Unidade', comLoc('UNIDADE', 'UNI_DESCRICAO', UNIDADES, mapaUnidades, 'unidades'))}
                </div>
            </PettIf>
            <PettIf condicional={!!previa}>
                <div className="fw-bold mb-1">Estes {previa?.length ?? 0} produto(s) serão alterados</div>
                <div style={{ maxHeight: '55vh', overflow: 'auto' }}>
                    <PettGrid listagem={previa ?? []}>
                        <PettColumn field="PRO_CODIGO" header="Código" align="right" alignHeader="right"></PettColumn>
                        <PettColumn field="PRO_NOME" header="Nome"></PettColumn>
                    </PettGrid>
                </div>
            </PettIf>
            {rodape(previa
                ? <>
                    <PettButton caption="Voltar" icone="undo" click={() => setPrevia(null)} disabled={gravando}/>
                    <PettButton caption="Confirmar Alteração" icone="checkmark" click={gravarOutros} disabled={gravando || previa.length === 0}/>
                </>
                : <PettButton caption="Ver Produtos" icone="search" click={previaOutros} disabled={gravando}/>)}
        </PettModal>

        {/* tabela de precos */}
        <PettModal show={acao === 'tabelaprecos'} title="Atualizar Tabela de Preços dos Produtos" size="md" fechar={false}>
            <div className="small mb-2">Marque as tabelas. A descrição, a margem e o preço de cada uma serão atualizados pela tabela padrão nos produtos marcados para usar as tabelas padrão.</div>
            {[1, 2, 3, 4, 5, 6].map((n) => (
                <div className="row g-1 mb-1 align-items-end" key={n}>
                    <PettFieldCheck size="col-auto" name={'T' + n} value={!!marcadas['T' + n]} set={setMarcadas} disabled={gravando}/>
                    <PettFieldText size="col" label={'TABELA ' + n} name={'D' + n} value={tabela['TAB_DESCRICAO' + n] ?? ''} readOnly disabled/>
                    <PettFieldFloat size="col-4" label="MARGEM %" name={'M' + n} value={tabela['TAB_MARGEM' + n] ?? 0} readOnly disabled minDigits={2} maxDigits={4}/>
                </div>
            ))}
            <div className="small mt-2">A tabela padrão é alterada no cadastro Tabela de Preços.</div>
            {rodape(<PettButton caption="Atualizar Produtos" icone="checkmark" click={atualizarTabela} disabled={gravando}/>)}
        </PettModal>

        <GruposLoc showModal={loc === 'grupo'} onCloseModal={(data) => fecharLoc(data, setFiltros, mapaGrupo)}/>
        <FamiliasLoc showModal={loc === 'familia'} onCloseModal={(data) => fecharLoc(data, setFiltros, mapaFamilia)}/>
        <MarcasLoc showModal={loc === 'marca'} onCloseModal={(data) => fecharLoc(data, setFiltros, mapaMarca)}/>
        <FornecedoresLoc showModal={loc === 'fornecedor'} onCloseModal={(data) => fecharLoc(data, setFiltros, mapaFornecedor)}/>
        <AlmoxarifadosLoc showModal={loc === 'almoxarifado'} onCloseModal={(data) => fecharLoc(data, setEstoque, mapaAlmox)}/>
        <VendedoresLoc showModal={loc === 'vendedor'} onCloseModal={(data) => fecharLoc(data, setEstoque, mapaVendedor)}/>
        <MarkupsLoc showModal={loc === 'markup'} onCloseModal={(data) => { setLoc(''); if (data?.LOC) recalcular('MARGEM', { PRO_MARKUPCODIGO: String(data.MKP_CODIGO) }); }}/>
        <NaturezasLoc showModal={loc === 'naturezas'} onCloseModal={(data) => fecharLoc(data, setOutros, mapaNaturezas)}/>
        <ClassFiscalLoc showModal={loc === 'classfiscal'} onCloseModal={(data) => fecharLoc(data, setOutros, mapaClassFiscal)}/>
        <IcmsLoc showModal={loc === 'icms'} onCloseModal={(data) => fecharLoc(data, setOutros, mapaIcms)}/>
        <IpiLoc showModal={loc === 'ipi'} onCloseModal={(data) => fecharLoc(data, setOutros, mapaIpi)}/>
        <PisCofinsLoc showModal={loc === 'pis'} onCloseModal={(data) => fecharLoc(data, setOutros, mapaPis)}/>
        <PisCofinsLoc showModal={loc === 'cofins'} onCloseModal={(data) => fecharLoc(data, setOutros, mapaCofins)}/>
        <IssLoc showModal={loc === 'iss'} onCloseModal={(data) => fecharLoc(data, setOutros, mapaIss)}/>
        <UnidadesLoc showModal={loc === 'unidades'} onCloseModal={(data) => fecharLoc(data, setOutros, mapaUnidades)}/>
        <BeneficiosLoc showModal={loc === 'beneficio'} onCloseModal={(data) => fecharLoc(data, setOutros, mapaBeneficio)}/>
    </>
}

export default ProdutosAtualizar;
