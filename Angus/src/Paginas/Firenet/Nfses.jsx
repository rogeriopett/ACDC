//Atualizacoes:
//2026.12.11 - Criado: Notas Fiscais de Servico Eletronicas (port do FormNfse do Firenet; rota firenet/nfses do Phill). Listagem (filtros do
//             FormNfseLoc), capa com as abas Geral (tomador copiado do cliente pelo Phill ao salvar), Totais / Impostos, Forma de Pagamento,
//             Reforma Tributaria e Outros, e o item (NfsesItens; um item por nota, como no Firenet). Botoes Transmitir (op enviar:
//             envia a DPS, grava o retorno e finaliza a nota autorizada) e Finalizar (finalizar: contas a receber), Imprimir (DANFSE),
//             Relatorios (NfsesRel), Enviar por e-mail (email + EmailsEnviar) e os menus Prefeitura (buscar NFS-e, informar protocolo,
//             cancelar, inutilizar), XML (arquivos, ZIP, associar XML baixado), Funcoes (duplicar, novo lote, mov. financeiro, contas a
//             receber, excluir) e Utilitarios (zipar XMLs do mes). O retorno da prefeitura e o log aparecem numa janela.
//2026.12.17 - Abre com a ultima pesquisa do usuario e grava a pesquisa ao pesquisar e ao limpar (usePesquisaSalva, tabela SQLS).
import { useContext, useEffect, useRef, useState } from 'react';
import { useParams } from 'react-router-dom';

import { PettAlert } from 'pett-componentes';
import { PettBadge } from 'pett-componentes';
import { PettButton } from 'pett-componentes';
import { PettColumn } from 'pett-componentes';
import { PettFieldDate } from 'pett-componentes';
import { PettFieldDrop } from 'pett-componentes';
import { PettFieldFloat } from 'pett-componentes';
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
import { useLocalizar, CLIENTES, CONDICOES, VENDEDORES } from '../../Hooks/useLocalizar';
import { useTabela } from '../../Hooks/useTabela';
import { useVendedorUsuario } from '../../Hooks/useVendedorUsuario';
import AtualizadoPor from '../../Componentes/AtualizadoPor.jsx';
import BarraOpcoes from '../../Componentes/BarraOpcoes';
import BarraSuperior from '../../Componentes/BarraSuperior';
import ClientesLoc from '../../Componentes/Localizadores/ClientesLoc';
import ColunaCentral from '../../Componentes/ColunaCentral';
import CondicoesLoc from '../../Componentes/Localizadores/CondicoesLoc';
import EmailsEnviar from './EmailsEnviar';
import Loading from '../../Componentes/Loading';
import NfesArquivos from './NfesArquivos';
import NfesMovimentos from './NfesMovimentos';
import NfsesItens from './NfsesItens';
import NfsesRel from './NfsesRel';
import Rodape from '../../Componentes/Rodape';
import Sentinela from '../../Componentes/Sentinela';
import VendedoresLoc from '../../Componentes/Localizadores/VendedoresLoc';
import ZiparDFE from '../../Componentes/ZiparDFE';
import { selectCstIss, selectDiaVencimento, selectFinalidadeNfse, selectFormaPagamento, selectGovernamental, selectGovernamentalOpNfse, selectRetencaoIss, selectRetencaoRespIss, selectStatusVendas } from '../../Combox.js';
import { base64ParaBytes, baixarBase64, formatarDataFb, formatarDataStr, formatarDataStr2, formatarMoeda, formatarMoedaStr, hoje, pdfViewer, primeiroDiaMes, tratarCatch, ultimoDiaMes } from '../../Funcoes';

const mapaClientes   = { NFS_CLIENTE: 'CLI_CODIGO', NFS_TOMNOME: 'CLI_NOME', NFS_CONDICAO: 'CLI_CONDICAO', CPG_DESCRICAO: 'CPG_DESCRICAO', NFS_FORMAPAGTO: 'CPG_FORMAPAGTO' };
const mapaCondicoes  = { NFS_CONDICAO: 'CPG_CODIGO', CPG_DESCRICAO: 'CPG_DESCRICAO', NFS_FORMAPAGTO: 'CPG_FORMAPAGTO' };
const mapaVendedores = { NFS_VENDEDOR: 'VEN_CODIGO', VEN_NOME: 'VEN_NOME' };

const pesquisaVazia = {
    datainicial: formatarDataFb(primeiroDiaMes()),
    datafinal: formatarDataFb(ultimoDiaMes()),
    NFS_CODIGO: '',
    NFS_NUMERONOTA: '',
    NFS_CLIENTE: '',
    NFS_TOMNOME: '',
    NFS_STATUS: 'T',
};

const filtros = (pesquisa) => ({ ...pesquisa, datainicial: formatarDataFb(pesquisa.datainicial), datafinal: formatarDataFb(pesquisa.datafinal) });

const vazio = {
    NFS_CODIGO: '',
    NFS_STATUS: 'A',
    NFS_CLIENTE: '',
    NFS_TOMNOME: '',
    NFS_VENDEDOR: '',
    VEN_NOME: '',
    NFS_CONDICAO: '',
    CPG_DESCRICAO: '',
    NFS_FORMAPAGTO: '',
    NFS_DIAPREFERENCIAL: '0',
    NFS_DTEMISSAO: hoje,
    NFS_CSTISS: '1 - TRIBUTACAO NO MUNICIPIO',
    NFS_RETENCAO: '',
    NFS_RETENCAORESP: '',
    NFS_FINALIDADE: '0 - NFS-E REGULAR',
    NFS_GOVERNAMENTAL: '0 - NENHUM',
    NFS_GOVERNAMENTALOP: '0 - NENHUM',
    NFS_GOVERNAMENTALALIQRED: 0,
    NFS_MOVIMENTAFINANCEIRO: 'S',
    NFS_OBSERVACOES: '',
    NFS_INFOADICIONAIS: '',
    NFS_OBRACODIGO: '',
    NFS_OBRAART: '',
    NFS_INTERMEDIARIOCPFCNPJ: '',
    NFS_INTERMEDIARIOIM: '',
    NFS_INTERMEDIARIONOME: '',
    NFS_VALORPIS: 0,
    NFS_VALORCOFINS: 0,
    NFS_VALORINSS: 0,
    NFS_VALORIR: 0,
    NFS_VALORCSLL: 0,
    NFS_VALOROUTRASRET: 0,
};

// so os campos que o Phill le da capa (LerCampos de Firenet.Nfses); o resto e calculado ou copiado do cliente.
const transformarDados = (d) => ({
    NFS_CODIGO: d.NFS_CODIGO ?? '',
    NFS_DTEMISSAO: formatarDataFb(d.NFS_DTEMISSAO) || '',
    NFS_CLIENTE: d.NFS_CLIENTE ?? '',
    NFS_VENDEDOR: d.NFS_VENDEDOR ?? '',
    NFS_CONDICAO: d.NFS_CONDICAO ?? '',
    NFS_FORMAPAGTO: d.NFS_FORMAPAGTO ?? '',
    NFS_DIAPREFERENCIAL: d.NFS_DIAPREFERENCIAL ?? '',
    NFS_CSTISS: d.NFS_CSTISS ?? '',
    NFS_RETENCAO: d.NFS_RETENCAO ?? '',
    NFS_RETENCAORESP: d.NFS_RETENCAORESP ?? '',
    NFS_FINALIDADE: d.NFS_FINALIDADE ?? '',
    NFS_GOVERNAMENTAL: d.NFS_GOVERNAMENTAL ?? '',
    NFS_GOVERNAMENTALOP: d.NFS_GOVERNAMENTALOP ?? '',
    NFS_GOVERNAMENTALALIQRED: d.NFS_GOVERNAMENTALALIQRED ?? '',
    NFS_OBSERVACOES: d.NFS_OBSERVACOES ?? '',
    NFS_INFOADICIONAIS: d.NFS_INFOADICIONAIS ?? '',
    NFS_OBRACODIGO: d.NFS_OBRACODIGO ?? '',
    NFS_OBRAART: d.NFS_OBRAART ?? '',
    NFS_INTERMEDIARIOCPFCNPJ: d.NFS_INTERMEDIARIOCPFCNPJ ?? '',
    NFS_INTERMEDIARIOIM: d.NFS_INTERMEDIARIOIM ?? '',
    NFS_INTERMEDIARIONOME: d.NFS_INTERMEDIARIONOME ?? '',
    NFS_VALORPIS: d.NFS_VALORPIS ?? '',
    NFS_VALORCOFINS: d.NFS_VALORCOFINS ?? '',
    NFS_VALORINSS: d.NFS_VALORINSS ?? '',
    NFS_VALORIR: d.NFS_VALORIR ?? '',
    NFS_VALORCSLL: d.NFS_VALORCSLL ?? '',
    NFS_VALOROUTRASRET: d.NFS_VALOROUTRASRET ?? '',
});

const statusNfse = {
    A: { rotulo: 'ABERTA', cor: 'blue' },
    F: { rotulo: 'FINALIZADA', cor: 'green' },
    C: { rotulo: 'CANCELADA', cor: 'red' },
    I: { rotulo: 'INUTILIZADA', cor: 'orange' },
};

const badgeStatus = (status) => {
    const s = statusNfse[status];
    return s ? <PettBadge variant={s.cor} contador={false}>{s.rotulo}</PettBadge> : (status ?? '');
};

// codigos de cancelamento do CancelarNota1Click do Firenet.
const selectCodigoCancelamento = [
    { value: '1', label: '1 - ERRO DE EMISSÃO' },
    { value: '2', label: '2 - SERVIÇO NÃO CONCLUÍDO' },
    { value: '3', label: '3 - RPS CANCELADO NA EMISSÃO' },
];

function Nfses() {
    const { logout, empresaSelecionada } = useContext(AuthContext);
    const { id } = useParams();
    const { localizar, selecionar } = useLocalizar();
    const { listagem, setListagem, carregando, carregarMais, final, listar, erro } = useListagem('firenet/nfses', 'Nfses listar', logout);
    const { vendedor } = useVendedorUsuario();
    const { pesquisa, setPesquisa, carregarPesquisa, gravarPesquisa } = usePesquisaSalva('Nfses', pesquisaVazia);
    const [ itens, setItens ] = useState([]);
    const [ itemModal, setItemModal ] = useState(null);     // { NSI_CODIGO } com o NfsesItens aberto ('' = incluir)
    const [ parametros, setParametros ] = useState({});     // op parametros (padroes da nota e do item, ambiente)
    const [ showClientesLoc, setShowClientesLoc ] = useState(false);
    const [ showCondicoesLoc, setShowCondicoesLoc ] = useState(false);
    const [ showVendedoresLoc, setShowVendedoresLoc ] = useState(false);
    const [ showRelatorios, setShowRelatorios ] = useState(false);
    const [ showArquivos, setShowArquivos ] = useState(false);
    const [ showZipar, setShowZipar ] = useState(false);
    const [ showReceber, setShowReceber ] = useState(false);
    const [ retorno, setRetorno ] = useState(null);         // { titulo, texto } da janela do retorno da prefeitura
    const [ protocolo, setProtocolo ] = useState(null);     // { NUMERONOTA, PROTOCOLO, DATAHORA } com o modal aberto
    const [ cancelamento, setCancelamento ] = useState(null); // { CODIGO, JUSTIFICATIVA } com o modal aberto
    const [ envioEmail, setEnvioEmail ] = useState(null);   // { inicial, anexos } do envio por e-mail aberto
    const inputXml = useRef(null);

    const aposVisualizar = (dados) => setItens(dados.ITENS || []);

    const {
        cancelarEdicao,
        cancelarInsercao,
        carregandoRegistro,
        disableFields,
        editar,
        inserir,
        operacao,
        registro: nfse,
        salvar,
        setOperacao,
        setRegistro: setNfse,
        visualizar,
    } = useTabela('firenet/nfses', vazio, 'NFS_CODIGO', 'NFS_TOMNOME', transformarDados, aposVisualizar);

    const hSalvar    = () => salvar(listagem, setListagem);
    const hEditar    = () => editar(nfse);
    const hListagem  = () => setOperacao('listar');
    const hPesquisar = () => { setOperacao('listar'); gravarPesquisa(pesquisa); listar(filtros(pesquisa), true); };

    // /nfses/:id abre a nota direto; senao, a listagem.
    useEffect(() => {
        if (Number(id) > 0) visualizar({ NFS_CODIGO: id }); else listar(carregarPesquisa().then(filtros), true);
        //eslint-disable-next-line
    },[id]);

    // padroes da NFS-e e do item e o ambiente (PAR_TIPOAMBIENTENFSE: 1 producao, 2 homologacao).
    useEffect(() => {
        (async () => {
            const formData = new FormData();
            formData.set('op', 'parametros');
            formData.set('empresa', empresaSelecionada.value);
            try {
                const response = await Api.post('firenet/nfses', formData);
                if (response.data.erro === 'S') throw response;
                setParametros(response.data.msg ?? {});
            } catch (error) {
                tratarCatch('Nfses parametros', error, logout);
            }
        })();
        //eslint-disable-next-line
    },[empresaSelecionada.value]);

    const homologacao = String(parametros.PAR_TIPOAMBIENTENFSE ?? '').trim().charAt(0) === '2';

    function reset() {
        setPesquisa(pesquisaVazia);
        gravarPesquisa(pesquisaVazia);
        listar(filtros(pesquisaVazia), true);
    }

    // TBNfseAfterInsert do Firenet (o Phill aplica os mesmos padroes ao gravar).
    function novo() {
        setItens([]);
        inserir({
            NFS_RETENCAO: parametros.PAR_NFSERETENCAO ?? '',
            NFS_RETENCAORESP: parametros.PAR_NFSERETENCAORESP ?? '',
            NFS_INFOADICIONAIS: parametros.PAR_NFSEINFOADICIONAIS ?? '',
            NFS_SERIE: parametros.PAR_NFSESERIE ?? '',
            NFS_DTEMISSAO: hoje,
            NFS_VENDEDOR: vendedor?.VEN_CODIGO ?? '',
            VEN_NOME: vendedor?.VEN_NOME ?? '',
        });
    }

    // atualiza a tela e a linha da listagem com a nota que o Phill devolveu.
    function aplicarNfse(dados) {
        if (!dados) return;
        setNfse(dados);
        setItens(dados.ITENS || []);
        setListagem(prev => prev.map(l => String(l.NFS_CODIGO) === String(dados.NFS_CODIGO)
            ? { ...l, NFS_STATUS: dados.NFS_STATUS, NFS_NUMERONOTA: dados.NFS_NUMERONOTA, NFS_VALORLIQUIDO: dados.NFS_VALORLIQUIDO, NFS_TOTALSERVICOS: dados.NFS_TOTALSERVICOS }
            : l));
    }

    async function chamar(op, extras = {}) {
        const formData = new FormData();
        formData.set('op', op);
        formData.set('empresa', empresaSelecionada.value);
        formData.set('NFS_CODIGO', nfse.NFS_CODIGO);
        for (const campo in extras) formData.set(campo, extras[campo] ?? '');
        const response = await Api.post('firenet/nfses', formData);
        if (response.data.erro === 'S') throw response;
        return response.data.msg;
    }

    // chama a op com a mensagem de espera; erro vai para o tratarCatch e devolve null.
    async function executar(op, espera, extras = {}) {
        PettMensagem.carregando('Processando...', espera);
        try {
            const dados = await chamar(op, extras);
            PettMensagem.fechar();
            return dados;
        } catch (error) {
            PettMensagem.fechar();
            tratarCatch('Nfses ' + op, error, logout);
            return null;
        }
    }

    // ops que devolvem a nota (visualizar).
    async function funcaoNota(op, pergunta, sucesso) {
        if (pergunta && !await PettMensagem.confirmar('Confirma?', pergunta)) return;
        const dados = await executar(op, 'Aguarde...');
        if (!dados) return;
        aplicarNfse(dados);
        if (sucesso) PettMensagem.sucesso('Yessss!', sucesso);
    }

    // ###### PREFEITURA ######

    // EnviarNFSe1Click: envia e, autorizada, finaliza a nota. O retorno e o log aparecem na janela.
    async function transmitir() {
        if (!await PettMensagem.confirmar('Transmitir a NFS-e?', 'A NFS-e ' + nfse.NFS_CODIGO + ' será enviada para a prefeitura. Se for autorizada, ela é finalizada em seguida (contas a receber).')) return;
        const r = await executar('enviar', 'Enviando a NFS-e para a prefeitura...');
        if (!r) return;
        aplicarNfse(r.NFSE);
        setRetorno({ titulo: r.AUTORIZADA === 'S' ? 'NFS-e ' + nfse.NFS_CODIGO + ' autorizada' : 'NFS-e ' + nfse.NFS_CODIGO + ' não autorizada', texto: r.LOG });
    }

    async function finalizar() {
        if (!await PettMensagem.confirmar('Finalizar a nota?', 'A NFS-e ' + nfse.NFS_CODIGO + ' será finalizada e as contas a receber serão geradas.')) return;
        const r = await executar('finalizar', 'Finalizando a NFS-e...');
        if (!r) return;
        aplicarNfse(r.NFSE);
        setRetorno({ titulo: 'NFS-e ' + nfse.NFS_CODIGO + ' finalizada', texto: r.LOG });
    }

    // BuscarNFSe1Click: consulta a DPS pelo recibo e busca o XML da NFS-e.
    async function buscar() {
        const r = await executar('consultar', 'Consultando a NFS-e na prefeitura...');
        if (!r) return;
        aplicarNfse(r.NFSE);
        setRetorno({ titulo: 'Consulta da NFS-e ' + nfse.NFS_CODIGO, texto: r.LOG });
    }

    async function gravarProtocolo() {
        const dados = await executar('protocolo', 'Gravando o protocolo...', protocolo);
        if (!dados) return;
        setProtocolo(null);
        aplicarNfse(dados);
        PettMensagem.sucesso('Yessss!', 'Protocolo gravado.');
    }

    // CancelarNota1Click: justificativa e codigo. Se o cancelamento ja foi registrado (o estorno falhou antes), so refaz o estorno.
    async function cancelarNfse() {
        if (nfse.NFS_CANCELAMENTODATA) {
            if (!await PettMensagem.confirmar('Refazer o estorno?', 'A NFS-e ' + nfse.NFS_CODIGO + ' já foi cancelada na prefeitura. As contas a receber em aberto serão canceladas.')) return;
            confirmarCancelamento({ CODIGO: '', JUSTIFICATIVA: '' });
            return;
        }
        setCancelamento({ CODIGO: '1', JUSTIFICATIVA: '' });
    }

    async function confirmarCancelamento(dados = cancelamento) {
        const texto = String(dados.JUSTIFICATIVA ?? '').replace(/\s+/g, ' ').trim();
        if (!nfse.NFS_CANCELAMENTODATA && (texto.length < 15 || texto.length > 50)) {
            PettMensagem.aviso('Ooops!', 'A justificativa deve ter entre 15 e 50 caracteres.');
            return;
        }
        const r = await executar('cancelar', 'Cancelando a NFS-e...', { CODIGO: dados.CODIGO, JUSTIFICATIVA: texto });
        if (!r) return;
        setCancelamento(null);
        aplicarNfse(r.NFSE);
        setRetorno({ titulo: 'NFS-e ' + nfse.NFS_CODIGO + ' cancelada', texto: r.LOG });
    }

    // ###### IMPRESSAO, ARQUIVOS E ENVIO ######

    async function danfse(baixar) {
        const pdf = await executar('danfse', 'Gerando o DANFSE...');
        if (!pdf) return;
        if (baixar) baixarBase64(pdf, 'NFSe-' + nfse.NFS_CODIGO + '.pdf', 'application/pdf');
        else pdfViewer(pdf);
    }

    async function baixarZip() {
        const dados = await executar('zip', 'Gerando o ZIP dos XMLs...');
        if (dados) baixarBase64(dados.ARQUIVO, dados.NOME, 'application/zip');
    }

    // AssociarArquivoXMLBaixado1Click: o XML baixado do portal vira o <chave>-NFSe.xml da nota.
    async function associarXml(e) {
        const arquivo = e.target.files?.[0];
        e.target.value = '';
        if (!arquivo) return;
        const formData = new FormData();
        formData.set('op', 'associarxml');
        formData.set('empresa', empresaSelecionada.value);
        formData.set('NFS_CODIGO', nfse.NFS_CODIGO);
        formData.append('ARQUIVO', arquivo);
        PettMensagem.carregando('Processando...', 'Enviando o arquivo XML...');
        try {
            const response = await Api.post('firenet/nfses', formData);
            PettMensagem.fechar();
            if (response.data.erro === 'S') throw response;
            PettMensagem.sucesso('Yessss!', 'Arquivo associado com sucesso.');
        } catch (error) {
            PettMensagem.fechar();
            tratarCatch('Nfses associarxml', error, logout);
        }
    }

    // EnviarNFSePorEmail1Click/GerarEmail: XML e DANFSE anexados, assunto e conta do vendedor.
    async function enviarEmail() {
        const dados = await executar('email', 'Preparando o e-mail com o XML e o DANFSE...');
        if (!dados) return;
        const anexos = (dados.ANEXOS ?? []).map(a => new File([base64ParaBytes(a.ARQUIVO)], a.NOME, { type: a.TIPO }));
        setEnvioEmail({ inicial: dados.EMAIL, anexos });
    }

    // ###### ITENS ######

    function itemClose(dados) {
        setItemModal(null);
        if (dados && Object.keys(dados).length > 0) aplicarNfse(dados);
    }

    async function excluirItens() {
        if (!await PettMensagem.confirmar('Itens da NFS-e', 'Eliminar todos os itens?')) return;
        const dados = await executar('excluiritens', 'Excluindo os itens...');
        if (dados) aplicarNfse(dados);
    }

    async function excluirNota() {
        if (!await PettMensagem.confirmar('Confirma Exclusão?', 'Excluir a NFS-e ' + nfse.NFS_CODIGO + '?')) return;
        const dados = await executar('excluir', 'Excluindo a NFS-e...');
        if (dados === null) return;
        setListagem(prev => prev.filter(l => String(l.NFS_CODIGO) !== String(nfse.NFS_CODIGO)));
        setOperacao('listar');
    }

    // ###### ESTADO DA NOTA ######

    const visualizando = operacao === 'visualizar';
    const temProtocolo = String(nfse.NFS_PROTOCOLO ?? '').trim() !== '';
    // depois de autorizada (protocolo), finalizada, cancelada ou inutilizada, a NFS-e nao pode mais ser alterada.
    const aberta = nfse.NFS_STATUS === 'A' && !temProtocolo;

    const menuImprimir = [
        { rotulo: 'DANFSE', onClick: () => danfse(false) },
        { rotulo: 'Baixar PDF do DANFSE', onClick: () => danfse(true) },
    ];

    const menuEnviar = [
        { rotulo: 'NFS-e por e-mail', onClick: enviarEmail, disabled: !(nfse.NFS_STATUS === 'F' || nfse.NFS_STATUS === 'C') },
    ];

    const menuPrefeitura = [
        { rotulo: 'Buscar NFS-e na prefeitura', onClick: buscar,
          disabled: !(visualizando && nfse.NFS_STATUS === 'A' && String(nfse.NFS_RECIBO ?? '').trim() !== '' && !(Number(nfse.NFS_NUMERONOTA) > 0)) },
        { rotulo: 'Informar protocolo de autorização', onClick: () => setProtocolo({ NUMERONOTA: '', PROTOCOLO: '', DATAHORA: '' }),
          disabled: !(visualizando && nfse.NFS_STATUS !== 'F' && nfse.NFS_STATUS !== 'C' && !temProtocolo) },
        { divisor: true },
        { rotulo: 'Cancelar NFS-e', onClick: cancelarNfse, disabled: !(visualizando && nfse.NFS_STATUS === 'F') },
        { rotulo: 'Inutilizar NFS-e', disabled: !(visualizando && aberta),
          onClick: () => funcaoNota('inutilizar', 'Deseja inutilizar esta NFS-e? Ela não poderá mais ser enviada nem alterada.', 'NFS-e inutilizada.') },
    ];

    const menuXml = [
        { rotulo: 'Arquivos XML da NFS-e', onClick: () => setShowArquivos(true), disabled: !visualizando },
        { rotulo: 'Baixar ZIP dos XMLs da NFS-e', onClick: baixarZip, disabled: !visualizando || nfse.NFS_STATUS === 'A' },
        { rotulo: 'Associar arquivo XML baixado', onClick: () => inputXml.current?.click(), disabled: !visualizando || nfse.NFS_STATUS === 'A' },
    ];

    const menuFuncoes = [
        { rotulo: 'Duplicar nota', disabled: !visualizando,
          onClick: () => funcaoNota('duplicar', 'Deseja duplicar a nota ' + nfse.NFS_CODIGO + '?', 'Nota de serviço duplicada com sucesso!') },
        { rotulo: 'Atribuir novo lote', disabled: !(visualizando && aberta),
          onClick: () => funcaoNota('novolote', 'Atribuir um novo número de lote (DPS) a esta NFS-e?', 'Novo lote atribuído.') },
        { rotulo: 'Alterar campo movimentação financeiro', disabled: !(visualizando && nfse.NFS_STATUS === 'A'),
          onClick: () => funcaoNota('movfinanceiro', 'Deseja alterar o campo Mov. Financeiro para ' + (nfse.NFS_MOVIMENTAFINANCEIRO === 'S' ? 'Não' : 'Sim') + '?') },
        { divisor: true },
        { rotulo: 'Localizar a nota no contas a receber', onClick: () => setShowReceber(true), disabled: !visualizando || nfse.NFS_STATUS === 'A' },
        { divisor: true },
        { rotulo: 'Excluir NFS-e', onClick: excluirNota, disabled: !(visualizando && aberta) },
    ];

    const menuUtilitarios = [
        { rotulo: 'Zipar arquivos XML', onClick: () => setShowZipar(true) },
    ];

    return <>
        <BarraSuperior />
        <BarraOpcoes titulo="Notas Fiscais de Serviço Eletrônicas" linkBack="/">
            <PettButton caption="Localizar"   icone="search"          click={hListagem}               condicional={visualizando}/>
            <PettButton caption="Novo"        icone="plus"            click={novo}                    condicional={visualizando || operacao === 'listar'}/>
            <PettButton caption="Editar"      icone="pencil"          click={hEditar}                 condicional={visualizando && aberta}/>
            <PettButton caption="Salvar"      icone="checkmark"       click={hSalvar}                 condicional={operacao === 'inserir' || operacao === 'atualizar'}/>
            <PettButton caption="Cancelar"    icone="cancel"          click={cancelarInsercao}        condicional={operacao === 'inserir'}/>
            <PettButton caption="Cancelar"    icone="cancel"          click={cancelarEdicao}          condicional={operacao === 'atualizar'}/>
            <PettButton caption="Transmitir"  icone="upload_to_cloud" click={transmitir}              condicional={visualizando && aberta}/>
            <PettButton caption="Finalizar"   icone="done"            click={finalizar}               condicional={visualizando && nfse.NFS_STATUS === 'A' && temProtocolo}/>
            <PettButton caption="Imprimir"    icone="print"           menu={menuImprimir}             condicional={visualizando}/>
            <PettButton caption="Relatórios"  icone="print"           click={() => setShowRelatorios(true)} condicional={visualizando || operacao === 'listar'}/>
            <PettButton caption="Enviar"      icone="paper_plane"     menu={menuEnviar}               condicional={visualizando}/>
            <PettButton caption="Prefeitura"  icone="nfe"             menu={menuPrefeitura}           condicional={visualizando}/>
            <PettButton caption="XML"         icone="folder"          menu={menuXml}                  condicional={visualizando}/>
            <PettButton caption="Funções"     icone="menu"            menu={menuFuncoes}              condicional={visualizando}/>
            <PettButton caption="Utilitários" icone="gear"            menu={menuUtilitarios}          condicional={visualizando || operacao === 'listar'}/>
            <AtualizadoPor usuario={nfse.NFS_USUARIO} data={nfse.NFS_DTATUALIZACAO} hora={nfse.NFS_HRATUALIZACAO} condicional={visualizando}/>
        </BarraOpcoes>

        <PettIf condicional={homologacao}>
            <div className="container-fluid pt-3">
                <PettAlert variant="orange" titulo="Ambiente de homologação">
                    A NFS-e está configurada para o ambiente de homologação (testes): as notas transmitidas não têm valor fiscal.
                </PettAlert>
            </div>
        </PettIf>

        <PettIf condicional={operacao === 'inserir' || operacao === 'atualizar' || visualizando}>
            <ColunaCentral left="false" right="false" className="container-fluid pt-3">
                <Loading status={carregandoRegistro}/>
                <PettIf condicional={!carregandoRegistro}>
                    <div className="row g-1 mb-3">
                        <div className="col-lg-2 col-md-4 col-sm-6 fs-6">Código: <span className="fw-bold">{nfse.NFS_CODIGO}</span></div>
                        <div className="col-lg-2 col-md-4 col-sm-6 fs-6">Núm. NFS-e: <span className="fw-bold">{nfse.NFS_NUMERONOTA}</span></div>
                        <div className="col-lg-2 col-md-4 col-sm-6 fs-6">Lote/DPS: <span className="fw-bold">{nfse.NFS_LOTE}</span></div>
                        <div className="col-lg-2 col-md-4 col-sm-6 fs-6">Emissão: <span className="fw-bold">{formatarDataStr(nfse.NFS_DTEMISSAO)}</span></div>
                        <div className="col-lg-2 col-md-4 col-sm-6 fs-6">Status: {badgeStatus(nfse.NFS_STATUS)}</div>
                        <div className="col-lg-2 col-md-4 col-sm-6 fs-6">Mov. Financeiro:&nbsp;
                            <PettBadge variant={nfse.NFS_MOVIMENTAFINANCEIRO === 'S' ? 'green' : 'red'} contador={false}>{nfse.NFS_MOVIMENTAFINANCEIRO === 'S' ? 'SIM' : 'NÃO'}</PettBadge>
                        </div>
                        <div className="col-lg-2 col-md-4 col-sm-6 fs-6">Pedido: <span className="fw-bold">{nfse.NFS_VENDA}</span></div>
                        <div className="col-lg-2 col-md-4 col-sm-6 fs-6">Total Serviços: <span className="fw-bold">{formatarMoedaStr(nfse.NFS_TOTALSERVICOS)}</span></div>
                        <div className="col-lg-2 col-md-4 col-sm-6 fs-6">Valor Líquido: <span className="fw-bold text-primary">{formatarMoedaStr(nfse.NFS_VALORLIQUIDO)}</span></div>
                        <div className="col-lg-6 col-md-12 col-sm-12 fs-6">Tomador: <span className="fw-bold">{nfse.NFS_CLIENTE ? nfse.NFS_CLIENTE + ' - ' + (nfse.NFS_TOMNOME ?? '') : ''}</span></div>
                    </div>

                    <PettTab className="mb-5">
                        <PettTabPanel header="Geral">
                            <div className="row g-1 mb-1">
                                <PettFieldLoc size="col-lg-2 col-md-3 col-sm-4" label="CLIENTE" name="NFS_CLIENTE" value={nfse.NFS_CLIENTE} set={setNfse} keyfilter="int" onClick={() => setShowClientesLoc(true)} onBlur={(e) => localizar(CLIENTES, e.target.value, setNfse, mapaClientes)} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldText size="col-lg-4 col-md-9 col-sm-8" label="NOME CLIENTE (TOMADOR)" name="NFS_TOMNOME" value={nfse.NFS_TOMNOME} readOnly disabled/>
                                <PettFieldLoc size="col-lg-2 col-md-3 col-sm-4" label="VENDEDOR" name="NFS_VENDEDOR" value={nfse.NFS_VENDEDOR} set={setNfse} keyfilter="int" onClick={() => setShowVendedoresLoc(true)} onBlur={(e) => localizar(VENDEDORES, e.target.value, setNfse, mapaVendedores)} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldText size="col-lg-4 col-md-9 col-sm-8" label="NOME VENDEDOR" name="VEN_NOME" value={nfse.VEN_NOME} readOnly disabled/>
                            </div>
                            <div className="row g-1 mb-1">
                                <PettFieldDate size="col-lg-2 col-md-3 col-sm-6" label="DATA EMISSÃO" name="NFS_DTEMISSAO" value={nfse.NFS_DTEMISSAO} set={setNfse} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldDrop size="col-lg-4 col-md-9 col-sm-6" label="NATUREZA (CST ISS)" name="NFS_CSTISS" value={nfse.NFS_CSTISS} set={setNfse} options={selectCstIss} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldDrop size="col-lg-2 col-md-4 col-sm-6" label="RETENÇÃO" name="NFS_RETENCAO" value={nfse.NFS_RETENCAO} set={setNfse} options={selectRetencaoIss} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldDrop size="col-lg-2 col-md-4 col-sm-6" label="RESP. RETENÇÃO" name="NFS_RETENCAORESP" value={nfse.NFS_RETENCAORESP} set={setNfse} options={selectRetencaoRespIss} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldDrop size="col-lg-2 col-md-4 col-sm-6" label="FINALIDADE" name="NFS_FINALIDADE" value={nfse.NFS_FINALIDADE} set={setNfse} options={selectFinalidadeNfse} readOnly={disableFields} disabled={disableFields}/>
                            </div>

                            <strong>Tomador</strong> <span className="small">(copiado do cadastro do cliente ao salvar)</span>
                            <div className="row g-1 mb-1 pt-1">
                                <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="CNPJ" name="NFS_TOMCNPJ" value={nfse.NFS_TOMCNPJ} readOnly disabled/>
                                <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="CPF" name="NFS_TOMCPF" value={nfse.NFS_TOMCPF} readOnly disabled/>
                                <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="INSCRIÇÃO ESTADUAL" name="NFS_TOMIE" value={nfse.NFS_TOMIE} readOnly disabled/>
                                <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="INSCRIÇÃO MUNICIPAL" name="NFS_TOMIM" value={nfse.NFS_TOMIM} readOnly disabled/>
                                <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="CONTATO" name="NFS_TOMCONTATO" value={nfse.NFS_TOMCONTATO} readOnly disabled/>
                                <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="FONE" name="NFS_TOMFONE1" value={nfse.NFS_TOMFONE1} readOnly disabled/>
                            </div>
                            <div className="row g-1 mb-1">
                                <PettFieldText size="col-lg-5 col-md-6 col-sm-12" label="ENDEREÇO" name="NFS_TOMENDERECO" value={nfse.NFS_TOMENDERECO} readOnly disabled/>
                                <PettFieldText size="col-lg-1 col-md-2 col-sm-4" label="NÚMERO" name="NFS_TOMNUMERO" value={nfse.NFS_TOMNUMERO} readOnly disabled/>
                                <PettFieldText size="col-lg-3 col-md-4 col-sm-8" label="COMPLEMENTO" name="NFS_TOMCOMPLEMENTO" value={nfse.NFS_TOMCOMPLEMENTO} readOnly disabled/>
                                <PettFieldText size="col-lg-3 col-md-4 col-sm-12" label="BAIRRO" name="NFS_TOMBAIRRO" value={nfse.NFS_TOMBAIRRO} readOnly disabled/>
                                <PettFieldText size="col-lg-3 col-md-4 col-sm-8" label="CIDADE" name="NFS_TOMCIDADE" value={nfse.NFS_TOMCIDADE} readOnly disabled/>
                                <PettFieldText size="col-lg-2 col-md-2 col-sm-4" label="CÓD. CIDADE" name="NFS_TOMCIDADECODIGO" value={nfse.NFS_TOMCIDADECODIGO} readOnly disabled/>
                                <PettFieldText size="col-lg-1 col-md-2 col-sm-4" label="UF" name="NFS_TOMESTADO" value={nfse.NFS_TOMESTADO} readOnly disabled/>
                                <PettFieldText size="col-lg-2 col-md-2 col-sm-4" label="CEP" name="NFS_TOMCEP" value={nfse.NFS_TOMCEP} readOnly disabled/>
                                <PettFieldText size="col-lg-4 col-md-6 col-sm-12" label="E-MAIL" name="NFS_TOMEMAIL" value={nfse.NFS_TOMEMAIL} readOnly disabled/>
                            </div>

                            <strong>Obra e intermediário</strong>
                            <div className="row g-1 mb-1 pt-1">
                                <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="CÓDIGO DA OBRA" name="NFS_OBRACODIGO" value={nfse.NFS_OBRACODIGO} set={setNfse} keyfilter="int" readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="NÚM. ART" name="NFS_OBRAART" value={nfse.NFS_OBRAART} set={setNfse} keyfilter="int" readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="INTERM. CPF/CNPJ" name="NFS_INTERMEDIARIOCPFCNPJ" value={nfse.NFS_INTERMEDIARIOCPFCNPJ} set={setNfse} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="INTERM. INSC. MUNICIPAL" name="NFS_INTERMEDIARIOIM" value={nfse.NFS_INTERMEDIARIOIM} set={setNfse} keyfilter="int" readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldText size="col-lg-4 col-md-12 col-sm-12" label="INTERM. NOME" name="NFS_INTERMEDIARIONOME" value={nfse.NFS_INTERMEDIARIONOME} set={setNfse} readOnly={disableFields} disabled={disableFields}/>
                            </div>
                            <div className="row g-1 mb-3">
                                <PettFieldTextArea size="col-lg-6 col-md-12" label="OBSERVAÇÕES" name="NFS_OBSERVACOES" value={nfse.NFS_OBSERVACOES} set={setNfse} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldTextArea size="col-lg-6 col-md-12" label="INFORMAÇÕES ADICIONAIS" name="NFS_INFOADICIONAIS" value={nfse.NFS_INFOADICIONAIS} set={setNfse} readOnly={disableFields} disabled={disableFields}/>
                            </div>

                            <div className="box shadow-sm">
                                <PettIf condicional={visualizando && aberta}>
                                    <div className="d-flex flex-wrap align-items-center gap-1">
                                        <PettButton caption="Inserir Item" icone="plus" click={() => setItemModal({ NSI_CODIGO: '' })} condicional={itens.length === 0}/>
                                        <PettButton caption="Excluir Todos" icone="trash_can" click={excluirItens} condicional={itens.length > 0}/>
                                        <span className="ms-2 small">A NFS-e tem um item só (o serviço prestado).</span>
                                    </div>
                                </PettIf>
                                <PettIf condicional={visualizando && !aberta}>
                                    <span className="ms-2">{nfse.NFS_STATUS === 'A' ? 'Esta NFS-e já foi autorizada e não pode ser alterada.' : 'Esta NFS-e não está em aberto.'}</span>
                                </PettIf>
                                <PettIf condicional={operacao === 'inserir' || operacao === 'atualizar'}>
                                    <span className="ms-2">Salve ou Cancele as alterações antes de inserir/alterar o item</span>
                                </PettIf>
                            </div>
                            <PettGrid className="mt-2" listagem={itens} rowSelect={(item) => { if (visualizando) setItemModal(item); }}>
                                <PettColumn field="NSI_CODIGO" header="Código"></PettColumn>
                                <PettColumn field="NSI_SERVICO" header="Serviço" align="center" alignHeader="center"></PettColumn>
                                <PettColumn field="NSI_DESCRICAO" header="Discriminação" body={(r) => String(r.NSI_DESCRICAO ?? '').slice(0, 120)}></PettColumn>
                                <PettColumn field="NSI_QUANTIDADE" header="Quantidade" align="right" alignHeader="right"></PettColumn>
                                <PettColumn field="NSI_VALORUNIT" header="Valor Unitário" body={(r) => formatarMoeda(r, 'NSI_VALORUNIT')} align="right" alignHeader="right"></PettColumn>
                                <PettColumn field="NSI_ALIQUOTA" header="% ISS" align="right" alignHeader="right"></PettColumn>
                                <PettColumn field="NSI_VALORISS" header="Valor ISS" body={(r) => formatarMoeda(r, 'NSI_VALORISS')} align="right" alignHeader="right"></PettColumn>
                                <PettColumn field="NSI_VALORTOTAL" header="Valor Total" body={(r) => formatarMoeda(r, 'NSI_VALORTOTAL')} align="right" alignHeader="right"></PettColumn>
                            </PettGrid>
                        </PettTabPanel>

                        <PettTabPanel header="Totais / Impostos">
                            <div className="row g-1 mb-3">
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="TOTAL SERVIÇOS" name="NFS_TOTALSERVICOS" value={nfse.NFS_TOTALSERVICOS} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="TOTAL DEDUÇÕES" name="NFS_TOTALDEDUCOES" value={nfse.NFS_TOTALDEDUCOES} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="DESC. CONDICIONADO" name="NFS_TOTALDESCCOND" value={nfse.NFS_TOTALDESCCOND} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="DESC. INCONDICIONADO" name="NFS_TOTALDESCINCOND" value={nfse.NFS_TOTALDESCINCOND} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="BASE CÁLCULO ISS" name="NFS_BASEISS" value={nfse.NFS_BASEISS} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="TOTAL ISS" name="NFS_TOTALISS" value={nfse.NFS_TOTALISS} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="TOTAL ISS RETIDO" name="NFS_VALORISSRETIDO" value={nfse.NFS_VALORISSRETIDO} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="CRÉDITO" name="NFS_VALORCREDITO" value={nfse.NFS_VALORCREDITO} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="VALOR LÍQUIDO" name="NFS_VALORLIQUIDO" value={nfse.NFS_VALORLIQUIDO} inputClass="fw-bold" readOnly disabled/>
                            </div>

                            <strong>Retenções federais</strong> <span className="small">(descontadas do valor líquido)</span>
                            <div className="row g-1 mb-3 pt-1">
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="PIS" name="NFS_VALORPIS" value={nfse.NFS_VALORPIS} set={setNfse} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="COFINS" name="NFS_VALORCOFINS" value={nfse.NFS_VALORCOFINS} set={setNfse} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="INSS" name="NFS_VALORINSS" value={nfse.NFS_VALORINSS} set={setNfse} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="IR" name="NFS_VALORIR" value={nfse.NFS_VALORIR} set={setNfse} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="CSLL" name="NFS_VALORCSLL" value={nfse.NFS_VALORCSLL} set={setNfse} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="OUTRAS RETENÇÕES" name="NFS_VALOROUTRASRET" value={nfse.NFS_VALOROUTRASRET} set={setNfse} readOnly={disableFields} disabled={disableFields}/>
                            </div>

                            <strong>Tributos aproximados</strong>
                            <div className="row g-1 pt-1">
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="FEDERAL" name="NFS_TOTALTRIBUTOSFED" value={nfse.NFS_TOTALTRIBUTOSFED} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="ESTADUAL" name="NFS_TOTALTRIBUTOSEST" value={nfse.NFS_TOTALTRIBUTOSEST} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="MUNICIPAL" name="NFS_TOTALTRIBUTOSMUN" value={nfse.NFS_TOTALTRIBUTOSMUN} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="IMPORTAÇÃO" name="NFS_TOTALTRIBUTOSIMP" value={nfse.NFS_TOTALTRIBUTOSIMP} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="TOTAL" name="NFS_TOTALTRIBUTOS" value={nfse.NFS_TOTALTRIBUTOS} readOnly disabled/>
                            </div>
                        </PettTabPanel>

                        <PettTabPanel header="Forma de Pagamento">
                            <div className="row g-1">
                                <PettFieldLoc size="col-lg-2 col-md-3 col-sm-4" label="CONDIÇÃO" name="NFS_CONDICAO" value={nfse.NFS_CONDICAO} set={setNfse} keyfilter="int" onClick={() => setShowCondicoesLoc(true)} onBlur={(e) => localizar(CONDICOES, e.target.value, setNfse, mapaCondicoes)} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldText size="col-lg-4 col-md-9 col-sm-8" label="DESCRIÇÃO CONDIÇÃO" name="CPG_DESCRICAO" value={nfse.CPG_DESCRICAO} readOnly disabled/>
                                <PettFieldDrop size="col-lg-3 col-md-6 col-sm-6" label="FORMA PAGAMENTO" name="NFS_FORMAPAGTO" value={nfse.NFS_FORMAPAGTO} set={setNfse} options={selectFormaPagamento} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldDrop size="col-lg-3 col-md-6 col-sm-6" label="DIA VENCIMENTO" name="NFS_DIAPREFERENCIAL" value={String(nfse.NFS_DIAPREFERENCIAL ?? '0')} set={setNfse} options={selectDiaVencimento} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldTextArea size="col-12" label="SIMULAÇÃO" name="NFS_CONDICAOMEMO" value={nfse.NFS_CONDICAOMEMO} rows={10} autoResize readOnly disabled font="font-monospace"/>
                            </div>
                        </PettTabPanel>

                        <PettTabPanel header="Reforma Tributária">
                            <strong>Ente governamental</strong>
                            <div className="row g-1 mb-3 pt-1">
                                <PettFieldDrop size="col-lg-3 col-md-4 col-sm-6" label="ENTE GOVERNAMENTAL" name="NFS_GOVERNAMENTAL" value={nfse.NFS_GOVERNAMENTAL} set={setNfse} options={selectGovernamental} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldDrop size="col-lg-6 col-md-8 col-sm-12" label="TIPO OPERAÇÃO" name="NFS_GOVERNAMENTALOP" value={nfse.NFS_GOVERNAMENTALOP} set={setNfse} options={selectGovernamentalOpNfse} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldFloat size="col-lg-3 col-md-4 col-sm-6" label="% REDUTOR" name="NFS_GOVERNAMENTALALIQRED" value={nfse.NFS_GOVERNAMENTALALIQRED} set={setNfse} minDigits={2} maxDigits={4} readOnly={disableFields} disabled={disableFields}/>
                            </div>
                            <strong>Totais IBS/CBS/IS</strong>
                            <div className="row g-1 pt-1">
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="BASE IBS/CBS" name="NFS_BASEIBSCBS" value={nfse.NFS_BASEIBSCBS} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="IBS MUN. VALOR" name="NFS_IBSMUNVALOR" value={nfse.NFS_IBSMUNVALOR} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="IBS MUN. DIFERIMENTO" name="NFS_IBSMUNDIFERIMENTO" value={nfse.NFS_IBSMUNDIFERIMENTO} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="IBS MUN. DEVOLUÇÃO" name="NFS_IBSMUNDEVOLUCAO" value={nfse.NFS_IBSMUNDEVOLUCAO} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="IBS EST. VALOR" name="NFS_IBSUFVALOR" value={nfse.NFS_IBSUFVALOR} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="IBS EST. DIFERIMENTO" name="NFS_IBSUFDIFERIMENTO" value={nfse.NFS_IBSUFDIFERIMENTO} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="IBS EST. DEVOLUÇÃO" name="NFS_IBSUFDEVOLUCAO" value={nfse.NFS_IBSUFDEVOLUCAO} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="IBS CRÉD. PRES." name="NFS_IBSCREDPRES" value={nfse.NFS_IBSCREDPRES} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="IBS TOTAL" name="NFS_IBSVALOR" value={nfse.NFS_IBSVALOR} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="CBS DIFERIMENTO" name="NFS_CBSDIFERIMENTO" value={nfse.NFS_CBSDIFERIMENTO} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="CBS DEVOLUÇÃO" name="NFS_CBSDEVOLUCAO" value={nfse.NFS_CBSDEVOLUCAO} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="CBS CRÉD. PRES." name="NFS_CBSCREDPRES" value={nfse.NFS_CBSCREDPRES} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="CBS TOTAL" name="NFS_CBSVALOR" value={nfse.NFS_CBSVALOR} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="BASE IS" name="NFS_BASEIS" value={nfse.NFS_BASEIS} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="TOTAL IS" name="NFS_TOTALIS" value={nfse.NFS_TOTALIS} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="TOTAL NF" name="NFS_VALORTOTALRTC" value={nfse.NFS_VALORTOTALRTC} inputClass="fw-bold" readOnly disabled/>
                            </div>
                        </PettTabPanel>

                        <PettTabPanel header="Outros">
                            <strong>Autorização</strong>
                            <div className="row g-1 mb-3 pt-1">
                                <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="NÚMERO DA NFS-E" name="NFS_NUMERONOTA" value={nfse.NFS_NUMERONOTA} readOnly disabled/>
                                <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="SÉRIE" name="NFS_SERIE" value={nfse.NFS_SERIE} readOnly disabled/>
                                <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="LOTE (DPS)" name="NFS_LOTE" value={nfse.NFS_LOTE} readOnly disabled/>
                                <PettFieldText size="col-lg-3 col-md-3 col-sm-6" label="RECIBO DE ENVIO" name="NFS_RECIBO" value={nfse.NFS_RECIBO} readOnly disabled/>
                                <PettFieldText size="col-lg-3 col-md-4 col-sm-6" label="DATA HORA RECIBO" name="NFS_RECIBODH" value={nfse.NFS_RECIBODH} readOnly disabled/>
                                <PettFieldText size="col-lg-6 col-md-8 col-sm-12" label="PROTOCOLO DE AUTORIZAÇÃO" name="NFS_PROTOCOLO" value={nfse.NFS_PROTOCOLO} readOnly disabled/>
                                <PettFieldText size="col-lg-3 col-md-4 col-sm-6" label="DATA HORA PROTOCOLO" name="NFS_PROTOCOLODH" value={nfse.NFS_PROTOCOLODH} readOnly disabled/>
                                <PettFieldText size="col-lg-3 col-md-4 col-sm-6" label="CONSULTADA" name="NFS_CONSULTADA" value={nfse.NFS_CONSULTADA} readOnly disabled/>
                                <PettFieldText size="col-lg-6 col-md-12" label="CHAVE DE ACESSO" name="NFS_CHAVEACESSO" value={nfse.NFS_CHAVEACESSO} readOnly disabled/>
                                <PettFieldText size="col-lg-6 col-md-12" label="ID DA DPS" name="NFS_IDDPS" value={nfse.NFS_IDDPS} readOnly disabled/>
                                <PettFieldText size="col-12" label="LINK PARA CONSULTA" name="NFS_LINK" value={nfse.NFS_LINK} readOnly disabled/>
                            </div>
                            <PettIf condicional={String(nfse.NFS_LINK ?? '').startsWith('http')}>
                                <div className="mb-3"><a href={nfse.NFS_LINK} target="_blank" rel="noreferrer">Abrir a NFS-e no portal</a></div>
                            </PettIf>
                            <strong>Cancelamento</strong>
                            <div className="row g-1 mb-3 pt-1">
                                <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="CÓDIGO" name="NFS_CANCELAMENTOCODIGO" value={nfse.NFS_CANCELAMENTOCODIGO} readOnly disabled/>
                                <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="DATA" name="NFS_CANCELAMENTODATA" value={formatarDataStr(nfse.NFS_CANCELAMENTODATA)} readOnly disabled/>
                                <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="HORA" name="NFS_CANCELAMENTOHORA" value={nfse.NFS_CANCELAMENTOHORA} readOnly disabled/>
                                <PettFieldText size="col-lg-6 col-md-12" label="MOTIVO" name="NFS_CANCELAMENTOMOTIVO" value={nfse.NFS_CANCELAMENTOMOTIVO} readOnly disabled/>
                            </div>
                            <strong>Baixa</strong>
                            <div className="row g-1 pt-1">
                                <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="DATA CADASTRO" name="NFS_DTCADASTRO" value={formatarDataStr(nfse.NFS_DTCADASTRO)} readOnly disabled/>
                                <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="DATA BAIXA" name="NFS_BAIXADATA" value={formatarDataStr(nfse.NFS_BAIXADATA)} readOnly disabled/>
                                <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="BAIXADO POR" name="NFS_BAIXAPOR" value={nfse.NFS_BAIXAPOR} readOnly disabled/>
                            </div>
                        </PettTabPanel>
                    </PettTab>
                </PettIf>
            </ColunaCentral>
        </PettIf>

        <PettIf condicional={operacao === 'listar' || operacao === ''}>
            <ColunaCentral left="false" right="false" className="container-fluid pt-3">
                <div className="row mb-3 g-1">
                    <PettFieldText size="col-xl-1 col-lg-2 col-md-3 col-sm-4" label="CÓDIGO" name="NFS_CODIGO" value={pesquisa.NFS_CODIGO} set={setPesquisa} keyfilter="int"/>
                    <PettFieldText size="col-xl-1 col-lg-2 col-md-3 col-sm-4" label="NÚM. NFS-E" name="NFS_NUMERONOTA" value={pesquisa.NFS_NUMERONOTA} set={setPesquisa} keyfilter="int"/>
                    <PettFieldDate size="col-xl-2 col-lg-2 col-md-3 col-sm-4" label="EMISSÃO INICIAL" name="datainicial" value={pesquisa.datainicial} set={setPesquisa}/>
                    <PettFieldDate size="col-xl-2 col-lg-2 col-md-3 col-sm-4" label="EMISSÃO FINAL" name="datafinal" value={pesquisa.datafinal} set={setPesquisa}/>
                    <PettFieldDrop size="col-xl-2 col-lg-2 col-md-3 col-sm-4" label="STATUS" name="NFS_STATUS" value={pesquisa.NFS_STATUS} options={selectStatusVendas} set={setPesquisa}/>
                    <PettFieldText size="col-xl-1 col-lg-2 col-md-2 col-sm-3" label="CÓD. CLIENTE" name="NFS_CLIENTE" value={pesquisa.NFS_CLIENTE} set={setPesquisa} keyfilter="int"/>
                    <PettFieldText size="col-xl-3 col-lg-4 col-md-6 col-sm-5" label="TOMADOR" name="NFS_TOMNOME" value={pesquisa.NFS_TOMNOME} set={setPesquisa}/>
                </div>

                <div className="box shadow-sm">
                    <PettButton caption="Pesquisar" icone="search" click={hPesquisar}/>
                    <PettButton caption="Limpar" icone="reset" click={reset}/>
                </div>

                <PettGrid className="my-4" listagem={listagem} rowSelect={(item) => visualizar(item)}>
                    <PettColumn field="NFS_CODIGO" header="Código" sortable></PettColumn>
                    <PettColumn field="NFS_NUMERONOTA" header="Núm. NFS-e" sortable></PettColumn>
                    <PettColumn field="NFS_DTEMISSAO" header="Emissão" body={(r) => formatarDataStr2(r, 'NFS_DTEMISSAO')} sortable></PettColumn>
                    <PettColumn field="NFS_CLIENTE" header="Cliente" sortable></PettColumn>
                    <PettColumn field="NFS_TOMNOME" header="Tomador" sortable></PettColumn>
                    <PettColumn field="NFS_STATUS" header="Status" body={(r) => badgeStatus(r.NFS_STATUS)} align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="NFS_VALORLIQUIDO" header="Valor Líquido" body={(r) => formatarMoeda(r, 'NFS_VALORLIQUIDO')} align="right" alignHeader="right"></PettColumn>
                    <PettColumn field="VEN_NOME" header="Vendedor"></PettColumn>
                </PettGrid>
                <Sentinela onIntersect={() => carregarMais(operacao, filtros(pesquisa))} carregando={carregando} final={final} length={listagem.length} erro={erro}/>
            </ColunaCentral>
        </PettIf>

        <Rodape />
        <ClientesLoc showModal={showClientesLoc} onCloseModal={(data) => { selecionar(data, setNfse, mapaClientes); setShowClientesLoc(false); }}/>
        <CondicoesLoc showModal={showCondicoesLoc} onCloseModal={(data) => { selecionar(data, setNfse, mapaCondicoes); setShowCondicoesLoc(false); }}/>
        <VendedoresLoc showModal={showVendedoresLoc} onCloseModal={(data) => { selecionar(data, setNfse, mapaVendedores); setShowVendedoresLoc(false); }}/>
        <input type="file" ref={inputXml} accept=".xml,text/xml,application/xml" className="d-none" onChange={associarXml}/>

        <PettIf condicional={!!itemModal}>
            <NfsesItens showModal={!!itemModal} onCloseModal={itemClose} nfse={nfse} item={itemModal ?? { NSI_CODIGO: '' }} aberta={aberta} parametros={parametros}/>
        </PettIf>
        <PettIf condicional={showRelatorios}>
            <NfsesRel showModal={showRelatorios} onCloseModal={() => setShowRelatorios(false)}/>
        </PettIf>
        <PettIf condicional={showArquivos}>
            <NfesArquivos showModal={showArquivos} onCloseModal={() => setShowArquivos(false)} endpoint="firenet/nfses"
                chave={{ NFS_CODIGO: nfse.NFS_CODIGO }} documento={'da NFS-e ' + nfse.NFS_CODIGO} podeZip={nfse.NFS_STATUS !== 'A'}/>
        </PettIf>
        <PettIf condicional={showReceber}>
            <NfesMovimentos showModal={showReceber} onCloseModal={() => setShowReceber(false)} tipo="receber"
                endpoint="firenet/nfses" chave={{ NFS_CODIGO: nfse.NFS_CODIGO }} documento={'da NFS-e ' + nfse.NFS_CODIGO}/>
        </PettIf>
        <PettIf condicional={showZipar}>
            <ZiparDFE showModal={showZipar} onCloseModal={() => setShowZipar(false)} endpoint="firenet/nfses" tipo="NFSE"/>
        </PettIf>
        <PettIf condicional={!!envioEmail}>
            <EmailsEnviar showModal={!!envioEmail} inicial={envioEmail?.inicial} anexosFixos={envioEmail?.anexos ?? []}
                onCloseModal={() => setEnvioEmail(null)}/>
        </PettIf>

        <PettModal show={!!retorno} title={retorno?.titulo ?? ''} fechar={false} size="lg">
            <div className="font-monospace small" style={{ whiteSpace: 'pre-wrap', maxHeight: '60vh', overflow: 'auto' }}>{retorno?.texto}</div>
            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-end">
                    <PettButton caption="Fechar" icone="cancel" click={() => setRetorno(null)}/>
                </div>
            </PettModal.Footer>
        </PettModal>

        <PettModal show={!!protocolo} title={'Protocolo de autorização da NFS-e ' + nfse.NFS_CODIGO} fechar={false} size="md">
            <div className="row g-1">
                <PettFieldText size="col-4" label="NÚMERO DA NFS-E" name="NUMERONOTA" value={protocolo?.NUMERONOTA ?? ''} set={setProtocolo} keyfilter="int"/>
                <PettFieldText size="col-8" label="PROTOCOLO" name="PROTOCOLO" value={protocolo?.PROTOCOLO ?? ''} set={setProtocolo}/>
                <PettFieldText size="col-12" label="DATA E HORA DO PROTOCOLO" name="DATAHORA" value={protocolo?.DATAHORA ?? ''} set={setProtocolo}/>
            </div>
            <div className="small mt-2">Use quando a NFS-e foi autorizada e o retorno não chegou. Ex.: 11/12/2026 14:35:20.</div>
            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-end gap-1">
                    <PettButton caption="Gravar" icone="checkmark" click={gravarProtocolo}/>
                    <PettButton caption="Cancelar" icone="cancel" click={() => setProtocolo(null)}/>
                </div>
            </PettModal.Footer>
        </PettModal>

        <PettModal show={!!cancelamento} title={'Cancelar a NFS-e ' + nfse.NFS_CODIGO} fechar={false} size="md">
            <div className="row g-1">
                <PettFieldDrop size="col-12" label="CÓDIGO DE CANCELAMENTO" name="CODIGO" value={cancelamento?.CODIGO ?? '1'} set={setCancelamento} options={selectCodigoCancelamento}/>
                <PettFieldTextArea size="col-12" label="JUSTIFICATIVA (15 A 50 CARACTERES)" name="JUSTIFICATIVA" value={cancelamento?.JUSTIFICATIVA ?? ''} set={setCancelamento} rows={2} maxLength={50}/>
            </div>
            <div className="small mt-2">
                O cancelamento é registrado na prefeitura e, em seguida, as contas a receber em aberto da nota são canceladas. As contas já
                baixadas aparecem no resultado, para o estorno manual.
            </div>
            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-end gap-1">
                    <PettButton caption="Cancelar NFS-e" icone="checkmark" click={() => confirmarCancelamento()}/>
                    <PettButton caption="Voltar" icone="cancel" click={() => setCancelamento(null)}/>
                </div>
            </PettModal.Footer>
        </PettModal>
    </>
}

export default Nfses;
