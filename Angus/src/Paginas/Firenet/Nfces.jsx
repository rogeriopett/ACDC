//Atualizacoes:
//2026.12.11 - Criado: Notas Fiscais de Consumidor Eletronicas (port do FormNfce do Firenet; rota firenet/nfces do Phill), etapa 1: consulta.
//             Listagem (filtros do FormNfceLoc + contingencia), capa so leitura com as abas Geral (itens), Totais / Impostos, Formas de
//             Pagamento, Reforma Tributaria, Outros e Logs da SEFAZ. Menus SEFAZ (informar protocolo), XML (arquivos, ZIP, associar XML
//             baixado), Funcoes (localizar no contas a receber e no estoque) e Utilitarios (zipar XMLs do mes). A NFC-e nasce no caixa;
//             a emissao, o DANFCE, os relatorios, a inutilizacao e as contingencias entram nas proximas etapas.
//2026.12.11 - Botao Imprimir: DANFCE (op danfce) na tela ou em PDF baixado.
//2026.12.14 - Etapa 3: SEFAZ com consultar, status do servico, cancelar (NFC-e autorizada) e inutilizar (NFC-e nao enviada), com a
//             justificativa num modal; Utilitarios com as Contingencias e a Inutilizacao de Faixa.
//2026.12.17 - Abre com a ultima pesquisa do usuario e grava a pesquisa ao pesquisar e ao limpar (usePesquisaSalva, tabela SQLS).
import { useContext, useEffect, useRef, useState } from 'react';
import { useNavigate, useParams } from 'react-router-dom';

import { PettAlert } from 'pett-componentes';
import { PettBadge } from 'pett-componentes';
import { PettButton } from 'pett-componentes';
import { PettColumn } from 'pett-componentes';
import { PettFieldDate } from 'pett-componentes';
import { PettFieldDrop } from 'pett-componentes';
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
import { useTabela } from '../../Hooks/useTabela';
import AtualizadoPor from '../../Componentes/AtualizadoPor.jsx';
import BarraOpcoes from '../../Componentes/BarraOpcoes';
import BarraSuperior from '../../Componentes/BarraSuperior';
import ColunaCentral from '../../Componentes/ColunaCentral';
import Loading from '../../Componentes/Loading';
import NfesArquivos from './NfesArquivos';
import NfesMovimentos from './NfesMovimentos';
import Rodape from '../../Componentes/Rodape';
import Sentinela from '../../Componentes/Sentinela';
import ZiparDFE from '../../Componentes/ZiparDFE';
import { selectStatusVendas } from '../../Combox.js';
import { baixarBase64, formatarDataFb, formatarDataStr, formatarDataStr2, formatarMoeda, formatarMoedaStr, pdfViewer, primeiroDiaMes, tratarCatch, ultimoDiaMes } from '../../Funcoes';

const pesquisaVazia = {
    datainicial: formatarDataFb(primeiroDiaMes()),
    datafinal: formatarDataFb(ultimoDiaMes()),
    NFC_CODIGO: '',
    NFC_CHAVEACESSO: '',
    NFC_CLIENTE: '',
    NFC_NOME: '',
    NFC_STATUS: 'T',
    NFC_CONTINGENCIA: 'T',
};

const filtros = (pesquisa) => ({ ...pesquisa, datainicial: formatarDataFb(pesquisa.datainicial), datafinal: formatarDataFb(pesquisa.datafinal) });

const vazio = { NFC_CODIGO: '', NFC_STATUS: '' };

// NFC_CONTINGENCIA: N normal, S emitida em contingencia off-line, P pendente de consulta na SEFAZ.
const selectContingencia = [
    { value: 'T', label: 'TODAS' },
    { value: 'N', label: 'NORMAL' },
    { value: 'S', label: 'EMITIDAS OFF-LINE' },
    { value: 'P', label: 'PENDENTES DE CONSULTA' },
];

const statusNfce = {
    A: { rotulo: 'ABERTA', cor: 'blue' },
    F: { rotulo: 'FINALIZADA', cor: 'green' },
    C: { rotulo: 'CANCELADA', cor: 'red' },
    I: { rotulo: 'INUTILIZADA', cor: 'orange' },
};

const contingenciaNfce = {
    S: { rotulo: 'OFF-LINE', cor: 'orange' },
    P: { rotulo: 'PENDENTE', cor: 'red' },
};

const badgeStatus = (status) => {
    const s = statusNfce[status];
    return s ? <PettBadge variant={s.cor} contador={false}>{s.rotulo}</PettBadge> : (status ?? '');
};

const badgeContingencia = (contingencia) => {
    const c = contingenciaNfce[contingencia];
    return c ? <PettBadge variant={c.cor} contador={false}>{c.rotulo}</PettBadge> : '';
};

const documentoConsumidor = (r) => r.NFC_CNPJ || r.NFC_CPF || '';

function Nfces() {
    const { logout, empresaSelecionada } = useContext(AuthContext);
    const { id } = useParams();
    const navigate = useNavigate();
    const { listagem, setListagem, carregando, carregarMais, final, listar, erro } = useListagem('firenet/nfces', 'Nfces listar', logout);
    const { pesquisa, setPesquisa, carregarPesquisa, gravarPesquisa } = usePesquisaSalva('Nfces', pesquisaVazia);
    const [ itens, setItens ] = useState([]);
    const [ pagamentos, setPagamentos ] = useState([]);
    const [ logs, setLogs ] = useState([]);
    const [ item, setItem ] = useState(null);               // item aberto (detalhe so leitura)
    const [ parametros, setParametros ] = useState({});     // op parametros (ambiente e contingencia)
    const [ showArquivos, setShowArquivos ] = useState(false);
    const [ showZipar, setShowZipar ] = useState(false);
    const [ movimentos, setMovimentos ] = useState('');     // 'receber' ou 'estoque' com o modal aberto
    const [ retorno, setRetorno ] = useState(null);         // { titulo, texto } da janela de texto (logs)
    const [ protocolo, setProtocolo ] = useState(null);     // { PROTOCOLO, DATAHORA } com o modal aberto
    const [ justificativa, setJustificativa ] = useState(null); // { op: 'cancelar' | 'inutilizar', JUSTIFICATIVA } com o modal aberto
    const inputXml = useRef(null);

    const aposVisualizar = (dados) => {
        setItens(dados.ITENS || []);
        setPagamentos(dados.PAGAMENTOS || []);
        setLogs(dados.LOGS || []);
    };

    const {
        carregandoRegistro,
        operacao,
        registro: nfce,
        setOperacao,
        setRegistro: setNfce,
        visualizar,
    } = useTabela('firenet/nfces', vazio, 'NFC_CODIGO', 'NFC_NOME', undefined, aposVisualizar);

    const hListagem  = () => setOperacao('listar');
    const hPesquisar = () => { setOperacao('listar'); gravarPesquisa(pesquisa); listar(filtros(pesquisa), true); };

    // /nfces/:id abre a nota direto; senao, a listagem.
    useEffect(() => {
        if (Number(id) > 0) visualizar({ NFC_CODIGO: id }); else listar(carregarPesquisa().then(filtros), true);
        //eslint-disable-next-line
    },[id]);

    // ambiente (PAR_TIPOAMBIENTENFCE: 1 producao, 2 homologacao) e contingencia (PAR_NFCETIPOEMISSAO: 9 = off-line).
    useEffect(() => {
        (async () => {
            const formData = new FormData();
            formData.set('op', 'parametros');
            formData.set('empresa', empresaSelecionada.value);
            try {
                const response = await Api.post('firenet/nfces', formData);
                if (response.data.erro === 'S') throw response;
                setParametros(response.data.msg ?? {});
            } catch (error) {
                tratarCatch('Nfces parametros', error, logout);
            }
        })();
        //eslint-disable-next-line
    },[empresaSelecionada.value]);

    const homologacao = String(parametros.PAR_TIPOAMBIENTENFCE ?? '').trim().charAt(0) === '2';
    const contingencia = String(parametros.PAR_NFCETIPOEMISSAO ?? '').trim().charAt(0) === '9';

    function reset() {
        setPesquisa(pesquisaVazia);
        gravarPesquisa(pesquisaVazia);
        listar(filtros(pesquisaVazia), true);
    }

    // atualiza a tela e a linha da listagem com a nota que o Phill devolveu.
    function aplicarNfce(dados) {
        if (!dados) return;
        setNfce(dados);
        aposVisualizar(dados);
        setListagem(prev => prev.map(l => String(l.NFC_CODIGO) === String(dados.NFC_CODIGO)
            ? { ...l, NFC_STATUS: dados.NFC_STATUS, NFC_PROTOCOLO: dados.NFC_PROTOCOLO, NFC_CONTINGENCIA: dados.NFC_CONTINGENCIA }
            : l));
    }

    // chama a op com a mensagem de espera; erro vai para o tratarCatch e devolve null.
    async function executar(op, espera, extras = {}) {
        const formData = new FormData();
        formData.set('op', op);
        formData.set('empresa', empresaSelecionada.value);
        formData.set('NFC_CODIGO', nfce.NFC_CODIGO);
        for (const campo in extras) formData.set(campo, extras[campo] ?? '');
        PettMensagem.carregando('Processando...', espera);
        try {
            const response = await Api.post('firenet/nfces', formData);
            PettMensagem.fechar();
            if (response.data.erro === 'S') throw response;
            return response.data.msg;
        } catch (error) {
            PettMensagem.fechar();
            tratarCatch('Nfces ' + op, error, logout);
            return null;
        }
    }

    async function gravarProtocolo() {
        const dados = await executar('protocolo', 'Gravando o protocolo...', protocolo);
        if (!dados) return;
        setProtocolo(null);
        aplicarNfce(dados);
        PettMensagem.sucesso('Yessss!', 'Protocolo gravado.');
    }

    // ConsultarNFCePelaChaveDeAcesso1Click: so informa (a pendente e resolvida nas contingencias).
    async function consultar() {
        const dados = await executar('consultar', 'Consultando a NFC-e na SEFAZ...');
        if (dados) setRetorno({ titulo: 'Consulta da NFC-e ' + nfce.NFC_CODIGO, texto: dados.LOG });
    }

    async function statusServico() {
        const dados = await executar('statusservico', 'Consultando o status do serviço na SEFAZ...');
        if (dados) setRetorno({ titulo: 'Status do serviço da NFC-e', texto: dados.LOG });
    }

    // cancelar (CancelarCupom1Click do caixa, NFC-e autorizada) e inutilizar (InutilizarNFCe1Click, NFC-e nunca enviada).
    async function gravarJustificativa() {
        const op = justificativa.op;
        if (String(justificativa.JUSTIFICATIVA ?? '').trim().length < 15) { PettMensagem.aviso('Ooops!', 'A justificativa deve ter no mínimo 15 caracteres.'); return; }
        const dados = await executar(op, op === 'cancelar' ? 'Cancelando a NFC-e na SEFAZ...' : 'Inutilizando o número na SEFAZ...',
            { JUSTIFICATIVA: justificativa.JUSTIFICATIVA });
        if (!dados) return;
        setJustificativa(null);
        aplicarNfce(dados.NFCE);
        if (op === 'cancelar') setRetorno({ titulo: 'NFC-e ' + nfce.NFC_CODIGO + ' cancelada', texto: dados.LOG });
        else PettMensagem.sucesso('Yessss!', dados.MENSAGEM);
    }

    async function danfce(baixar) {
        const pdf = await executar('danfce', 'Gerando o DANFCE...');
        if (!pdf) return;
        if (baixar) baixarBase64(pdf, 'NFCe-' + nfce.NFC_CODIGO + '.pdf', 'application/pdf');
        else pdfViewer(pdf);
    }

    async function baixarZip() {
        const dados = await executar('zip', 'Gerando o ZIP dos XMLs...');
        if (dados) baixarBase64(dados.ARQUIVO, dados.NOME, 'application/zip');
    }

    // AssociarArquivoXMLBaixado1Click: o XML baixado do portal vira o procNFCe/procCancNFCe/procInutNFCe da nota (pelo status).
    async function associarXml(e) {
        const arquivo = e.target.files?.[0];
        e.target.value = '';
        if (!arquivo) return;
        const formData = new FormData();
        formData.set('op', 'associarxml');
        formData.set('empresa', empresaSelecionada.value);
        formData.set('NFC_CODIGO', nfce.NFC_CODIGO);
        formData.append('ARQUIVO', arquivo);
        PettMensagem.carregando('Processando...', 'Enviando o arquivo XML...');
        try {
            const response = await Api.post('firenet/nfces', formData);
            PettMensagem.fechar();
            if (response.data.erro === 'S') throw response;
            PettMensagem.sucesso('Yessss!', 'Arquivo associado com sucesso.');
        } catch (error) {
            PettMensagem.fechar();
            tratarCatch('Nfces associarxml', error, logout);
        }
    }

    // ###### ESTADO DA NOTA ######

    const visualizando = operacao === 'visualizar';
    const temProtocolo = String(nfce.NFC_PROTOCOLO ?? '').trim() !== '';
    const totalQuantidade = itens.reduce((soma, i) => soma + (Number(i.NCI_QUANTIDADE) || 0), 0);

    const menuImprimir = [
        { rotulo: 'DANFCE', onClick: () => danfce(false) },
        { rotulo: 'Baixar PDF do DANFCE', onClick: () => danfce(true) },
    ];

    // inutilizar: nunca enviada (em aberto, sem protocolo e sem contingencia) ou marcada para inutilizar e ainda sem o protocolo.
    const podeInutilizar = visualizando && ((nfce.NFC_STATUS === 'A' && !temProtocolo && (nfce.NFC_CONTINGENCIA ?? 'N') === 'N')
        || (nfce.NFC_STATUS === 'I' && String(nfce.NFC_PROTOCOLOINUT ?? '').trim() === ''));

    const menuSefaz = [
        { rotulo: 'Consultar a NFC-e na SEFAZ', onClick: consultar, disabled: !visualizando || !nfce.NFC_CHAVEACESSO },
        { rotulo: 'Informar protocolo de autorização', onClick: () => setProtocolo({ PROTOCOLO: '', DATAHORA: '' }),
          disabled: !(visualizando && nfce.NFC_STATUS !== 'F' && nfce.NFC_STATUS !== 'C' && !(nfce.NFC_STATUS === 'A' && temProtocolo)) },
        { rotulo: 'Cancelar a NFC-e', onClick: () => setJustificativa({ op: 'cancelar', JUSTIFICATIVA: '' }),
          disabled: !(visualizando && nfce.NFC_STATUS === 'F' && temProtocolo) },
        { rotulo: 'Inutilizar a NFC-e', onClick: () => setJustificativa({ op: 'inutilizar', JUSTIFICATIVA: '' }), disabled: !podeInutilizar },
    ];

    const menuXml = [
        { rotulo: 'Arquivos XML da NFC-e', onClick: () => setShowArquivos(true), disabled: !visualizando },
        { rotulo: 'Baixar ZIP dos XMLs da NFC-e', onClick: baixarZip, disabled: !visualizando || nfce.NFC_STATUS === 'A' },
        { rotulo: 'Associar arquivo XML baixado', onClick: () => inputXml.current?.click(), disabled: !visualizando || nfce.NFC_STATUS === 'A' },
    ];

    const menuFuncoes = [
        { rotulo: 'Localizar a NFC-e no contas a receber', onClick: () => setMovimentos('receber'), disabled: !visualizando || nfce.NFC_STATUS === 'A' },
        { rotulo: 'Localizar a NFC-e na movimentação do estoque', onClick: () => setMovimentos('estoque'), disabled: !visualizando || nfce.NFC_STATUS === 'A' },
    ];

    const menuUtilitarios = [
        { rotulo: 'Contingências', onClick: () => navigate('/nfcescontingencias') },
        { rotulo: 'Inutilização de faixa de números', onClick: () => navigate('/nfcesinutilizadas') },
        { rotulo: 'Status do serviço na SEFAZ', onClick: statusServico },
        { rotulo: 'Zipar arquivos XML', onClick: () => setShowZipar(true) },
    ];

    return <>
        <BarraSuperior />
        <BarraOpcoes titulo="Notas Fiscais de Consumidor Eletrônicas" linkBack="/">
            <PettButton caption="Localizar"   icone="search" click={hListagem}             condicional={visualizando}/>
            <PettButton caption="Imprimir"    icone="print"  menu={menuImprimir}           condicional={visualizando}/>
            <PettButton caption="SEFAZ"       icone="nfe"    menu={menuSefaz}              condicional={visualizando}/>
            <PettButton caption="XML"         icone="folder" menu={menuXml}                condicional={visualizando}/>
            <PettButton caption="Funções"     icone="menu"   menu={menuFuncoes}            condicional={visualizando}/>
            <PettButton caption="Utilitários" icone="gear"   menu={menuUtilitarios}        condicional={visualizando || operacao === 'listar'}/>
            <AtualizadoPor usuario={nfce.NFC_USUARIO} data={nfce.NFC_DTATUALIZACAO} hora={nfce.NFC_HRATUALIZACAO} condicional={visualizando}/>
        </BarraOpcoes>

        <PettIf condicional={homologacao || contingencia}>
            <div className="container-fluid pt-3">
                <PettIf condicional={homologacao}>
                    <PettAlert variant="orange" titulo="Ambiente de homologação" className="mb-2">
                        A NFC-e está configurada para o ambiente de homologação (testes): os cupons transmitidos não têm valor fiscal.
                    </PettAlert>
                </PettIf>
                <PettIf condicional={contingencia}>
                    <PettAlert variant="red" titulo="Contingência off-line ligada">
                        Desde {formatarDataStr(parametros.PAR_NFCECONTINGENCIADATA)} {parametros.PAR_NFCECONTINGENCIAHORA ?? ''}.
                        {parametros.PAR_NFCECONTINGENCIAJUST ? ' Motivo: ' + parametros.PAR_NFCECONTINGENCIAJUST + '.' : ''}
                    </PettAlert>
                </PettIf>
            </div>
        </PettIf>

        <PettIf condicional={visualizando}>
            <ColunaCentral left="false" right="false" className="container-fluid pt-3">
                <Loading status={carregandoRegistro}/>
                <PettIf condicional={!carregandoRegistro}>
                    <div className="row g-1 mb-3">
                        <div className="col-lg-2 col-md-4 col-sm-6 fs-6">Número: <span className="fw-bold">{nfce.NFC_CODIGO}</span></div>
                        <div className="col-lg-2 col-md-4 col-sm-6 fs-6">Série: <span className="fw-bold">{nfce.NFC_SERIE}</span></div>
                        <div className="col-lg-2 col-md-4 col-sm-6 fs-6">Emissão: <span className="fw-bold">{formatarDataStr(nfce.NFC_DTEMISSAO)} {nfce.NFC_HRCADASTRO ?? ''}</span></div>
                        <div className="col-lg-2 col-md-4 col-sm-6 fs-6">Status: {badgeStatus(nfce.NFC_STATUS)} {badgeContingencia(nfce.NFC_CONTINGENCIA)}</div>
                        <div className="col-lg-2 col-md-4 col-sm-6 fs-6">Pedido: <span className="fw-bold">{nfce.NFC_VENDA}</span></div>
                        <div className="col-lg-2 col-md-4 col-sm-6 fs-6">Valor Total: <span className="fw-bold text-primary">{formatarMoedaStr(nfce.NFC_VALORTOTAL)}</span></div>
                        <div className="col-lg-6 col-md-12 col-sm-12 fs-6">Consumidor: <span className="fw-bold">{nfce.NFC_CLIENTE ? nfce.NFC_CLIENTE + ' - ' + (nfce.NFC_NOME ?? '') : ''}</span></div>
                        <div className="col-lg-6 col-md-12 col-sm-12 fs-6">Chave: <span className="fw-bold">{nfce.NFC_CHAVEACESSO}</span></div>
                    </div>

                    <PettTab className="mb-5">
                        <PettTabPanel header="Geral">
                            <div className="row g-1 mb-1">
                                <PettFieldText size="col-lg-2 col-md-3 col-sm-4" label="CLIENTE" name="NFC_CLIENTE" value={nfce.NFC_CLIENTE} readOnly disabled/>
                                <PettFieldText size="col-lg-4 col-md-9 col-sm-8" label="NOME" name="NFC_NOME" value={nfce.NFC_NOME} readOnly disabled/>
                                <PettFieldText size="col-lg-3 col-md-6 col-sm-6" label="CPF" name="NFC_CPF" value={nfce.NFC_CPF} readOnly disabled/>
                                <PettFieldText size="col-lg-3 col-md-6 col-sm-6" label="CNPJ" name="NFC_CNPJ" value={nfce.NFC_CNPJ} readOnly disabled/>
                            </div>
                            <div className="row g-1 mb-1">
                                <PettFieldText size="col-lg-2 col-md-3 col-sm-4" label="VENDEDOR" name="NFC_VENDEDOR" value={nfce.NFC_VENDEDOR} readOnly disabled/>
                                <PettFieldText size="col-lg-4 col-md-9 col-sm-8" label="NOME VENDEDOR" name="VEN_NOME" value={nfce.VEN_NOME} readOnly disabled/>
                                <PettFieldText size="col-lg-2 col-md-3 col-sm-4" label="CFOP" name="NFC_CFOP" value={nfce.NFC_CFOP} readOnly disabled/>
                                <PettFieldText size="col-lg-4 col-md-9 col-sm-8" label="NATUREZA" name="NAT_DESCRICAO" value={nfce.NAT_DESCRICAO} readOnly disabled/>
                            </div>
                            <div className="row g-1 mb-3">
                                <PettFieldText size="col-lg-3 col-md-6 col-sm-6" label="TIPO ATENDIMENTO" name="NFC_TIPOATENDIMENTO" value={nfce.NFC_TIPOATENDIMENTO} readOnly disabled/>
                                <PettFieldText size="col-lg-3 col-md-6 col-sm-6" label="TIPO CONSUMIDOR" name="NFC_TIPOCONSUMIDOR" value={nfce.NFC_TIPOCONSUMIDOR} readOnly disabled/>
                                <PettFieldText size="col-lg-3 col-md-6 col-sm-6" label="TIPO EMISSÃO" name="NFC_TIPOEMISSAO" value={nfce.NFC_TIPOEMISSAO} readOnly disabled/>
                                <PettFieldText size="col-lg-1 col-md-2 col-sm-4" label="MOV. ESTOQUE" name="NFC_MOVIMENTAESTOQUE" value={nfce.NFC_MOVIMENTAESTOQUE} readOnly disabled/>
                                <PettFieldText size="col-lg-2 col-md-4 col-sm-8" label="MOV. FINANCEIRO" name="NFC_MOVIMENTAFINANCEIRO" value={nfce.NFC_MOVIMENTAFINANCEIRO} readOnly disabled/>
                            </div>

                            <div className="d-flex flex-wrap align-items-center gap-3 mb-1">
                                <strong>Itens</strong>
                                <span className="small">{itens.length} {itens.length === 1 ? 'item' : 'itens'} · quantidade total {totalQuantidade.toLocaleString('pt-BR')}</span>
                            </div>
                            <PettGrid listagem={itens} rowSelect={(i) => setItem(i)}>
                                <PettColumn field="NCI_SEQUENCIA" header="Seq." align="center" alignHeader="center"></PettColumn>
                                <PettColumn field="NCI_PRODUTO" header="Produto"></PettColumn>
                                <PettColumn field="NCI_DESCRICAO" header="Descrição"></PettColumn>
                                <PettColumn field="NCI_UNIDADE" header="Un." align="center" alignHeader="center"></PettColumn>
                                <PettColumn field="NCI_QUANTIDADE" header="Quantidade" align="right" alignHeader="right"></PettColumn>
                                <PettColumn field="NCI_VALORUNIT" header="Valor Unitário" body={(r) => formatarMoeda(r, 'NCI_VALORUNIT')} align="right" alignHeader="right"></PettColumn>
                                <PettColumn field="NCI_DESCVALOR" header="Desconto" body={(r) => formatarMoeda(r, 'NCI_DESCVALOR')} align="right" alignHeader="right"></PettColumn>
                                <PettColumn field="NCI_VALORTOTAL" header="Valor Total" body={(r) => formatarMoeda(r, 'NCI_VALORTOTAL')} align="right" alignHeader="right"></PettColumn>
                                <PettColumn field="NCI_CFOP" header="CFOP" align="center" alignHeader="center"></PettColumn>
                            </PettGrid>
                        </PettTabPanel>

                        <PettTabPanel header="Totais / Impostos">
                            <div className="row g-1 mb-3">
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="TOTAL PRODUTOS" name="NFC_TOTALPRODUTOS" value={nfce.NFC_TOTALPRODUTOS} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="DESCONTO" name="NFC_DESCVALOR" value={nfce.NFC_DESCVALOR} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="ACRÉSCIMO" name="NFC_ACREVALOR" value={nfce.NFC_ACREVALOR} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="FRETE" name="NFC_VALORFRETE" value={nfce.NFC_VALORFRETE} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="VALOR TOTAL" name="NFC_VALORTOTAL" value={nfce.NFC_VALORTOTAL} inputClass="fw-bold" readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="CUSTO TOTAL" name="NFC_CUSTOTOTAL" value={nfce.NFC_CUSTOTOTAL} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="VALOR RECEBIDO" name="NFC_VALORRECEBIDO" value={nfce.NFC_VALORRECEBIDO} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="TROCO" name="NFC_VALORTROCO" value={nfce.NFC_VALORTROCO} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="LUCRO" name="NFC_LUCROVALOR" value={nfce.NFC_LUCROVALOR} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="COMISSÃO" name="NFC_TOTALCOMISSAO" value={nfce.NFC_TOTALCOMISSAO} readOnly disabled/>
                            </div>
                            <strong>Impostos</strong>
                            <div className="row g-1 mb-3 pt-1">
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="BASE ICMS" name="NFC_BASEICMS" value={nfce.NFC_BASEICMS} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="TOTAL ICMS" name="NFC_TOTALICMS" value={nfce.NFC_TOTALICMS} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="BASE ICMS ST" name="NFC_BASEICMSST" value={nfce.NFC_BASEICMSST} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="TOTAL ICMS ST" name="NFC_TOTALICMSST" value={nfce.NFC_TOTALICMSST} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="CRÉDITO ICMS SN" name="NFC_TOTALICMSCREDSN" value={nfce.NFC_TOTALICMSCREDSN} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="TOTAL FCP" name="NFC_TOTALFCP" value={nfce.NFC_TOTALFCP} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="TOTAL PIS" name="NFC_TOTALPIS" value={nfce.NFC_TOTALPIS} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="TOTAL COFINS" name="NFC_TOTALCOFINS" value={nfce.NFC_TOTALCOFINS} readOnly disabled/>
                            </div>
                            <strong>Tributos aproximados</strong>
                            <div className="row g-1 pt-1">
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="FEDERAL" name="NFC_TOTALTRIBUTOSFED" value={nfce.NFC_TOTALTRIBUTOSFED} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="ESTADUAL" name="NFC_TOTALTRIBUTOSEST" value={nfce.NFC_TOTALTRIBUTOSEST} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="MUNICIPAL" name="NFC_TOTALTRIBUTOSMUN" value={nfce.NFC_TOTALTRIBUTOSMUN} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="IMPORTAÇÃO" name="NFC_TOTALTRIBUTOSIMP" value={nfce.NFC_TOTALTRIBUTOSIMP} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="TOTAL" name="NFC_TOTALTRIBUTOS" value={nfce.NFC_TOTALTRIBUTOS} readOnly disabled/>
                            </div>
                        </PettTabPanel>

                        <PettTabPanel header="Formas de Pagamento">
                            <PettGrid listagem={pagamentos.filter(p => Number(p.NCP_VALOR) !== 0)}>
                                <PettColumn field="NCP_CONDICAO" header="Condição"></PettColumn>
                                <PettColumn field="CPG_DESCRICAO" header="Descrição"></PettColumn>
                                <PettColumn field="CPG_MEIOPAGAMENTO" header="Meio de Pagamento"></PettColumn>
                                <PettColumn field="CPG_TOTALPARCELAS" header="Parcelas" align="center" alignHeader="center"></PettColumn>
                                <PettColumn field="NCP_VALOR" header="Valor" body={(r) => formatarMoeda(r, 'NCP_VALOR')} align="right" alignHeader="right"></PettColumn>
                            </PettGrid>
                        </PettTabPanel>

                        <PettTabPanel header="Reforma Tributária">
                            <div className="row g-1">
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="BASE IBS/CBS" name="NFC_BASEIBSCBS" value={nfce.NFC_BASEIBSCBS} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="IBS MUN. VALOR" name="NFC_IBSMUNVALOR" value={nfce.NFC_IBSMUNVALOR} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="IBS EST. VALOR" name="NFC_IBSUFVALOR" value={nfce.NFC_IBSUFVALOR} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="IBS TOTAL" name="NFC_IBSVALOR" value={nfce.NFC_IBSVALOR} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="CBS TOTAL" name="NFC_CBSVALOR" value={nfce.NFC_CBSVALOR} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="IBS DIFERIMENTO" name="NFC_IBSUFDIFERIMENTO" value={(Number(nfce.NFC_IBSUFDIFERIMENTO) || 0) + (Number(nfce.NFC_IBSMUNDIFERIMENTO) || 0)} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="CBS DIFERIMENTO" name="NFC_CBSDIFERIMENTO" value={nfce.NFC_CBSDIFERIMENTO} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="BASE IS" name="NFC_BASEIS" value={nfce.NFC_BASEIS} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="TOTAL IS" name="NFC_TOTALIS" value={nfce.NFC_TOTALIS} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="TOTAL NF" name="NFC_VALORTOTALRTC" value={nfce.NFC_VALORTOTALRTC} inputClass="fw-bold" readOnly disabled/>
                            </div>
                        </PettTabPanel>

                        <PettTabPanel header="Outros">
                            <strong>Autorização</strong>
                            <div className="row g-1 mb-3 pt-1">
                                <PettFieldText size="col-lg-6 col-md-12" label="CHAVE DE ACESSO" name="NFC_CHAVEACESSO" value={nfce.NFC_CHAVEACESSO} readOnly disabled/>
                                <PettFieldText size="col-lg-3 col-md-6 col-sm-6" label="PROTOCOLO" name="NFC_PROTOCOLO" value={nfce.NFC_PROTOCOLO} readOnly disabled/>
                                <PettFieldText size="col-lg-3 col-md-6 col-sm-6" label="DATA HORA PROTOCOLO" name="NFC_PROTOCOLODH" value={nfce.NFC_PROTOCOLODH} readOnly disabled/>
                                <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="MODELO" name="NFC_MODELO" value={nfce.NFC_MODELO} readOnly disabled/>
                                <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="CÓD. NUMÉRICO" name="NFC_CODIGONUMERICO" value={nfce.NFC_CODIGONUMERICO} readOnly disabled/>
                                <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="NFC-E ORIGINAL" name="NFC_CODIGONFCE" value={nfce.NFC_CODIGONFCE} readOnly disabled/>
                                <PettFieldText size="col-lg-6 col-md-12" label="QR CODE" name="NFC_QRCODE" value={nfce.NFC_QRCODE} readOnly disabled/>
                            </div>
                            <strong>Cancelamento e inutilização</strong>
                            <div className="row g-1 mb-3 pt-1">
                                <PettFieldText size="col-lg-3 col-md-6 col-sm-6" label="PROTOCOLO CANCELAMENTO" name="NFC_PROTOCOLOCANC" value={nfce.NFC_PROTOCOLOCANC} readOnly disabled/>
                                <PettFieldText size="col-lg-3 col-md-6 col-sm-6" label="DATA HORA CANCELAMENTO" name="NFC_PROTOCOLOCANCDH" value={nfce.NFC_PROTOCOLOCANCDH} readOnly disabled/>
                                <PettFieldText size="col-lg-6 col-md-12" label="MOTIVO CANCELAMENTO" name="NFC_MOTIVOCANCELAMENTO" value={nfce.NFC_MOTIVOCANCELAMENTO} readOnly disabled/>
                                <PettFieldText size="col-lg-3 col-md-6 col-sm-6" label="PROTOCOLO INUTILIZAÇÃO" name="NFC_PROTOCOLOINUT" value={nfce.NFC_PROTOCOLOINUT} readOnly disabled/>
                                <PettFieldText size="col-lg-3 col-md-6 col-sm-6" label="DATA HORA INUTILIZAÇÃO" name="NFC_PROTOCOLOINUTDH" value={nfce.NFC_PROTOCOLOINUTDH} readOnly disabled/>
                                <PettFieldText size="col-lg-6 col-md-12" label="MOTIVO INUTILIZAÇÃO" name="NFC_MOTIVOINUTILIZACAO" value={nfce.NFC_MOTIVOINUTILIZACAO} readOnly disabled/>
                            </div>
                            <div className="row g-1">
                                <PettFieldTextArea size="col-lg-6 col-md-12" label="OBSERVAÇÕES" name="NFC_OBSERVACOES" value={nfce.NFC_OBSERVACOES} readOnly disabled/>
                                <PettFieldTextArea size="col-lg-6 col-md-12" label="INFORMAÇÕES AO FISCO" name="NFC_INFOADICFISCO" value={nfce.NFC_INFOADICFISCO} readOnly disabled/>
                            </div>
                        </PettTabPanel>

                        <PettTabPanel header="Logs">
                            <div className="small mb-2">Retornos da SEFAZ e operações registradas nesta NFC-e. Clique na linha para ver o texto completo.</div>
                            <PettGrid listagem={logs} rowSelect={(l) => setRetorno({ titulo: l.NCL_NOME + ' - ' + formatarDataStr(l.NCL_DATA) + ' ' + (l.NCL_HORA ?? ''), texto: l.NCL_DESCRICAO })}>
                                <PettColumn field="NCL_DATA" header="Data" body={(r) => formatarDataStr2(r, 'NCL_DATA')}></PettColumn>
                                <PettColumn field="NCL_HORA" header="Hora"></PettColumn>
                                <PettColumn field="NCL_NOME" header="Operação"></PettColumn>
                                <PettColumn field="NCL_USUARIO" header="Usuário"></PettColumn>
                                <PettColumn field="NCL_DESCRICAO" header="Descrição" body={(r) => String(r.NCL_DESCRICAO ?? '').slice(0, 100)}></PettColumn>
                            </PettGrid>
                        </PettTabPanel>
                    </PettTab>
                </PettIf>
            </ColunaCentral>
        </PettIf>

        <PettIf condicional={operacao === 'listar' || operacao === ''}>
            <ColunaCentral left="false" right="false" className="container-fluid pt-3">
                <div className="row mb-3 g-1">
                    <PettFieldText size="col-xl-1 col-lg-2 col-md-3 col-sm-4" label="NÚMERO" name="NFC_CODIGO" value={pesquisa.NFC_CODIGO} set={setPesquisa} keyfilter="int"/>
                    <PettFieldDate size="col-xl-2 col-lg-2 col-md-3 col-sm-4" label="EMISSÃO INICIAL" name="datainicial" value={pesquisa.datainicial} set={setPesquisa}/>
                    <PettFieldDate size="col-xl-2 col-lg-2 col-md-3 col-sm-4" label="EMISSÃO FINAL" name="datafinal" value={pesquisa.datafinal} set={setPesquisa}/>
                    <PettFieldDrop size="col-xl-2 col-lg-2 col-md-3 col-sm-4" label="STATUS" name="NFC_STATUS" value={pesquisa.NFC_STATUS} options={selectStatusVendas} set={setPesquisa}/>
                    <PettFieldDrop size="col-xl-2 col-lg-2 col-md-3 col-sm-4" label="CONTINGÊNCIA" name="NFC_CONTINGENCIA" value={pesquisa.NFC_CONTINGENCIA} options={selectContingencia} set={setPesquisa}/>
                    <PettFieldText size="col-xl-1 col-lg-2 col-md-3 col-sm-4" label="CÓD. CLIENTE" name="NFC_CLIENTE" value={pesquisa.NFC_CLIENTE} set={setPesquisa} keyfilter="int"/>
                    <PettFieldText size="col-xl-2 col-lg-4 col-md-6 col-sm-8" label="NOME" name="NFC_NOME" value={pesquisa.NFC_NOME} set={setPesquisa}/>
                    <PettFieldText size="col-xl-4 col-lg-6 col-md-6 col-sm-12" label="CHAVE DE ACESSO (OU PARTE)" name="NFC_CHAVEACESSO" value={pesquisa.NFC_CHAVEACESSO} set={setPesquisa} keyfilter="int"/>
                </div>
                <div className="small mb-2">Com o número ou a chave de acesso, o período não é considerado.</div>

                <div className="box shadow-sm">
                    <PettButton caption="Pesquisar" icone="search" click={hPesquisar}/>
                    <PettButton caption="Limpar" icone="reset" click={reset}/>
                </div>

                <PettGrid className="my-4" listagem={listagem} rowSelect={(i) => visualizar(i)}>
                    <PettColumn field="NFC_CODIGO" header="Número" sortable></PettColumn>
                    <PettColumn field="NFC_DTEMISSAO" header="Emissão" body={(r) => formatarDataStr2(r, 'NFC_DTEMISSAO')} sortable></PettColumn>
                    <PettColumn field="NFC_HRCADASTRO" header="Hora"></PettColumn>
                    <PettColumn field="NFC_CLIENTE" header="Cliente" sortable></PettColumn>
                    <PettColumn field="NFC_NOME" header="Nome" sortable></PettColumn>
                    <PettColumn field="NFC_CPF" header="CPF/CNPJ" body={documentoConsumidor}></PettColumn>
                    <PettColumn field="NFC_STATUS" header="Status" body={(r) => <>{badgeStatus(r.NFC_STATUS)} {badgeContingencia(r.NFC_CONTINGENCIA)}</>} align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="NFC_VALORTOTAL" header="Valor Total" body={(r) => formatarMoeda(r, 'NFC_VALORTOTAL')} align="right" alignHeader="right"></PettColumn>
                    <PettColumn field="VEN_NOME" header="Vendedor"></PettColumn>
                </PettGrid>
                <Sentinela onIntersect={() => carregarMais(operacao, filtros(pesquisa))} carregando={carregando} final={final} length={listagem.length} erro={erro}/>
            </ColunaCentral>
        </PettIf>

        <Rodape />
        <input type="file" ref={inputXml} accept=".xml,text/xml,application/xml" className="d-none" onChange={associarXml}/>

        <PettIf condicional={showArquivos}>
            <NfesArquivos showModal={showArquivos} onCloseModal={() => setShowArquivos(false)} endpoint="firenet/nfces"
                chave={{ NFC_CODIGO: nfce.NFC_CODIGO }} documento={'da NFC-e ' + nfce.NFC_CODIGO} podeZip={nfce.NFC_STATUS !== 'A'}/>
        </PettIf>
        <PettIf condicional={!!movimentos}>
            <NfesMovimentos showModal={!!movimentos} onCloseModal={() => setMovimentos('')} tipo={movimentos}
                endpoint="firenet/nfces" chave={{ NFC_CODIGO: nfce.NFC_CODIGO }} documento={'da NFC-e ' + nfce.NFC_CODIGO}/>
        </PettIf>
        <PettIf condicional={showZipar}>
            <ZiparDFE showModal={showZipar} onCloseModal={() => setShowZipar(false)} endpoint="firenet/nfces" tipo="NFCE"/>
        </PettIf>

        <PettModal show={!!item} title={'Item ' + (item?.NCI_SEQUENCIA ?? '') + ' - ' + (item?.NCI_DESCRICAO ?? '')} fechar={false} size="lg">
            <div className="row g-1 mb-1">
                <PettFieldText size="col-md-2 col-sm-4" label="PRODUTO" name="NCI_PRODUTO" value={item?.NCI_PRODUTO} readOnly disabled/>
                <PettFieldText size="col-md-6 col-sm-8" label="DESCRIÇÃO" name="NCI_DESCRICAO" value={item?.NCI_DESCRICAO} readOnly disabled/>
                <PettFieldText size="col-md-4 col-sm-12" label="CÓDIGO DE BARRAS" name="NCI_CODIGOBARRAS" value={item?.NCI_CODIGOBARRAS} readOnly disabled/>
                <PettFieldText size="col-md-2 col-sm-4" label="QUANTIDADE" name="NCI_QUANTIDADE" value={item?.NCI_QUANTIDADE} readOnly disabled/>
                <PettFieldText size="col-md-2 col-sm-4" label="UNIDADE" name="NCI_UNIDADE" value={item?.NCI_UNIDADE} readOnly disabled/>
                <PettFieldMoney size="col-md-2 col-sm-4" label="VALOR UNITÁRIO" name="NCI_VALORUNIT" value={item?.NCI_VALORUNIT} readOnly disabled/>
                <PettFieldMoney size="col-md-2 col-sm-4" label="DESCONTO" name="NCI_DESCVALOR" value={item?.NCI_DESCVALOR} readOnly disabled/>
                <PettFieldMoney size="col-md-2 col-sm-4" label="ACRÉSCIMO" name="NCI_VALORACESSORIAS" value={item?.NCI_VALORACESSORIAS} readOnly disabled/>
                <PettFieldMoney size="col-md-2 col-sm-4" label="VALOR TOTAL" name="NCI_VALORTOTAL" value={item?.NCI_VALORTOTAL} inputClass="fw-bold" readOnly disabled/>
            </div>
            <div className="row g-1 mb-1">
                <PettFieldText size="col-md-2 col-sm-4" label="CFOP" name="NCI_CFOP" value={item?.NCI_CFOP} readOnly disabled/>
                <PettFieldText size="col-md-2 col-sm-4" label="NCM" name="NCI_CLASSFISCAL" value={item?.NCI_CLASSFISCAL} readOnly disabled/>
                <PettFieldText size="col-md-2 col-sm-4" label="CEST" name="NCI_CEST" value={item?.NCI_CEST} readOnly disabled/>
                <PettFieldText size="col-md-3 col-sm-6" label="ORIGEM" name="NCI_ORIGEM" value={item?.NCI_ORIGEM} readOnly disabled/>
                <PettFieldText size="col-md-3 col-sm-6" label="ALMOXARIFADO" name="ALM_DESCRICAO" value={item?.ALM_DESCRICAO} readOnly disabled/>
                <PettFieldText size="col-md-2 col-sm-4" label="CST ICMS" name="NCI_CSTICMS" value={item?.NCI_CSTICMS} readOnly disabled/>
                <PettFieldText size="col-md-2 col-sm-4" label="% ICMS" name="NCI_ALIQICMS" value={item?.NCI_ALIQICMS} readOnly disabled/>
                <PettFieldMoney size="col-md-2 col-sm-4" label="VALOR ICMS" name="NCI_VALORICMS" value={item?.NCI_VALORICMS} readOnly disabled/>
                <PettFieldText size="col-md-2 col-sm-4" label="CST PIS/COFINS" name="NCI_CSTPIS" value={item?.NCI_CSTPIS} readOnly disabled/>
                <PettFieldMoney size="col-md-2 col-sm-4" label="VALOR PIS" name="NCI_VALORPIS" value={item?.NCI_VALORPIS} readOnly disabled/>
                <PettFieldMoney size="col-md-2 col-sm-4" label="VALOR COFINS" name="NCI_VALORCOFINS" value={item?.NCI_VALORCOFINS} readOnly disabled/>
            </div>
            <div className="row g-1">
                <PettFieldText size="col-md-2 col-sm-4" label="CST IBS/CBS" name="NCI_CSTIBSCBS" value={item?.NCI_CSTIBSCBS} readOnly disabled/>
                <PettFieldText size="col-md-2 col-sm-4" label="CLASSTRIB" name="NCI_CLASSTRIBIBSCBS" value={item?.NCI_CLASSTRIBIBSCBS} readOnly disabled/>
                <PettFieldMoney size="col-md-2 col-sm-4" label="BASE IBS/CBS" name="NCI_BASEIBSCBS" value={item?.NCI_BASEIBSCBS} readOnly disabled/>
                <PettFieldMoney size="col-md-2 col-sm-4" label="VALOR IBS" name="NCI_VALORIBS" value={item?.NCI_VALORIBS} readOnly disabled/>
                <PettFieldMoney size="col-md-2 col-sm-4" label="VALOR CBS" name="NCI_VALORCBS" value={item?.NCI_VALORCBS} readOnly disabled/>
                <PettFieldMoney size="col-md-2 col-sm-4" label="VALOR IS" name="NCI_VALORIS" value={item?.NCI_VALORIS} readOnly disabled/>
            </div>
            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-end">
                    <PettButton caption="Fechar" icone="cancel" click={() => setItem(null)}/>
                </div>
            </PettModal.Footer>
        </PettModal>

        <PettModal show={!!retorno} title={retorno?.titulo ?? ''} fechar={false} size="lg">
            <div className="font-monospace small" style={{ whiteSpace: 'pre-wrap', maxHeight: '60vh', overflow: 'auto' }}>{retorno?.texto}</div>
            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-end">
                    <PettButton caption="Fechar" icone="cancel" click={() => setRetorno(null)}/>
                </div>
            </PettModal.Footer>
        </PettModal>

        <PettModal show={!!justificativa} title={(justificativa?.op === 'cancelar' ? 'Cancelar' : 'Inutilizar') + ' a NFC-e ' + nfce.NFC_CODIGO} fechar={false} size="md">
            <div className="row g-1">
                <PettFieldTextArea size="col-12" label="JUSTIFICATIVA (MÍNIMO 15 CARACTERES)" name="JUSTIFICATIVA" value={justificativa?.JUSTIFICATIVA ?? ''} set={setJustificativa} rows={3} maxLength={255}/>
            </div>
            <div className="small mt-2">
                {justificativa?.op === 'cancelar'
                    ? 'O cancelamento é enviado para a SEFAZ (em geral, até 30 minutos depois da autorização). Depois, o estoque volta, as contas a receber são canceladas (as já pagas saem do fluxo de caixa) e o pedido de venda, se houver, é cancelado.'
                    : 'O número é inutilizado na SEFAZ e a NFC-e fica inutilizada. Se ela veio de um pedido (DAV) e ainda estava em aberto, o pedido volta para aberto.'}
            </div>
            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-end gap-1">
                    <PettButton caption={justificativa?.op === 'cancelar' ? 'Cancelar na SEFAZ' : 'Inutilizar na SEFAZ'} icone="checkmark" click={gravarJustificativa}/>
                    <PettButton caption="Fechar" icone="cancel" click={() => setJustificativa(null)}/>
                </div>
            </PettModal.Footer>
        </PettModal>

        <PettModal show={!!protocolo} title={'Protocolo de autorização da NFC-e ' + nfce.NFC_CODIGO} fechar={false} size="md">
            <div className="row g-1">
                <PettFieldText size="col-12" label="PROTOCOLO" name="PROTOCOLO" value={protocolo?.PROTOCOLO ?? ''} set={setProtocolo} keyfilter="int"/>
                <PettFieldText size="col-12" label="DATA E HORA DO PROTOCOLO" name="DATAHORA" value={protocolo?.DATAHORA ?? ''} set={setProtocolo}/>
            </div>
            <div className="small mt-2">Use quando a NFC-e foi autorizada e o retorno não chegou. Formato: DD/MM/AAAA HH:MM:SS-FF:FF (ex.: 11/12/2026 14:35:20-03:00).</div>
            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-end gap-1">
                    <PettButton caption="Gravar" icone="checkmark" click={gravarProtocolo}/>
                    <PettButton caption="Cancelar" icone="cancel" click={() => setProtocolo(null)}/>
                </div>
            </PettModal.Footer>
        </PettModal>
    </>
}

export default Nfces;
