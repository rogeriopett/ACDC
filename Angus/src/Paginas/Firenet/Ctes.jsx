//Atualizacoes:
//2026.12.16 - Criada a partir do FormConhecimentos do Firenet (rota firenet/ctes do Phill): capa com os participantes (copiados do
//             cadastro do cliente pelo Phill ao salvar), notas (CtesNotas), carga, veiculos (FrotasLoc), valores e ICMS, rodoviario e
//             aereo; botoes Transmitir e Finalizar; menus Imprimir (DACTE), Enviar (e-mail), SEFAZ (consultar, cancelar, inutilizar),
//             XML (arquivos, ZIP e recriar procCTe), Funcoes (recriar chave, dados de recebimento, contas a receber) e Utilitarios
//             (inutilizacao de faixa, zipar XMLs do mes e status do servico); Relatorios (CtesRel). /ctes/:id abre direto o CT-e.
//2026.12.17 - Abre com a ultima pesquisa do usuario e grava a pesquisa ao pesquisar e ao limpar (usePesquisaSalva, tabela SQLS).
import { useContext, useEffect, useState } from 'react';
import { useNavigate, useParams } from 'react-router-dom';

import { PettAlert } from 'pett-componentes';
import { PettBadge } from 'pett-componentes';
import { PettButton } from 'pett-componentes';
import { PettColumn } from 'pett-componentes';
import { PettFieldDate } from 'pett-componentes';
import { PettFieldDrop } from 'pett-componentes';
import { PettFieldFloat } from 'pett-componentes';
import { PettFieldLoc } from 'pett-componentes';
import { PettFieldMask } from 'pett-componentes';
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
import { useLocalizar, CLIENTES, CONDICOES, ICMS, NATUREZAS, VENDEDORES } from '../../Hooks/useLocalizar';
import AtualizadoPor from '../../Componentes/AtualizadoPor';
import BarraOpcoes from '../../Componentes/BarraOpcoes';
import BarraSuperior from '../../Componentes/BarraSuperior';
import ClientesLoc from '../../Componentes/Localizadores/ClientesLoc';
import ColunaCentral from '../../Componentes/ColunaCentral';
import CondicoesLoc from '../../Componentes/Localizadores/CondicoesLoc';
import FrotasLoc from '../../Componentes/Localizadores/FrotasLoc';
import IcmsLoc from '../../Componentes/Localizadores/IcmsLoc';
import Loading from '../../Componentes/Loading';
import NaturezasLoc from '../../Componentes/Localizadores/NaturezasLoc';
import Rodape from '../../Componentes/Rodape';
import Sentinela from '../../Componentes/Sentinela';
import VendedoresLoc from '../../Componentes/Localizadores/VendedoresLoc';
import ZiparDFE from '../../Componentes/ZiparDFE';
import CtesNotas from './CtesNotas';
import CtesRel from './CtesRel';
import EmailsEnviar from './EmailsEnviar';
import NfesArquivos from './NfesArquivos';
import NfesMovimentos from './NfesMovimentos';
import { selectAereoTarifaClasse, selectEntregaData, selectEntregaHora, selectFinalidadeCte, selectFormaPagamento, selectFormaPagtoServico, selectLotacao, selectModalCte, selectPagoPor, selectSeguroCte, selectSimNao, selectStatusVendas, selectTipoEmissaoCte, selectTipoServicoCte, selectTomadorCte, selectUnidadeMedidaCte } from '../../Combox';
import { base64ParaBytes, baixarBase64, formatarDataFb, formatarDataStr, formatarDataStr2, formatarMoeda, formatarMoedaStr, hoje, pdfViewer, primeiroDiaMes, tratarCatch, ultimoDiaMes } from '../../Funcoes';

const ENDPOINT = 'firenet/ctes';

const mapaRemetentes    = { CTE_REMETENTE: 'CLI_CODIGO', CTE_REMNOME: 'CLI_NOME' };
const mapaDestinatarios = { CTE_DESTINATARIO: 'CLI_CODIGO', CTE_DESNOME: 'CLI_NOME' };
const mapaExpedidores   = { CTE_EXPEDIDOR: 'CLI_CODIGO', CTE_EXPNOME: 'CLI_NOME' };
const mapaRecebedores   = { CTE_RECEBEDOR: 'CLI_CODIGO', CTE_RECNOME: 'CLI_NOME' };
const mapaTomadores     = { CTE_TOMADORCODIGO: 'CLI_CODIGO', CTE_TOMADORNOME: 'CLI_NOME' };
const mapaNaturezas     = { CTE_CFOP: 'NAT_CODIGO', CTE_CFOPDESC: 'NAT_DESCRICAO' };
const mapaVendedores    = { CTE_VENDEDOR: 'VEN_CODIGO', VEN_NOME: 'VEN_NOME' };
const mapaCondicoes     = { CTE_CONDICAO: 'CPG_CODIGO', CPG_DESCRICAO: 'CPG_DESCRICAO', CTE_FORMAPAGTO: 'CPG_FORMAPAGTO' };
const mapaIcms          = { CTE_CSTICMS: 'ICM_CODIGO', ICM_DESCRICAO: 'ICM_DESCRICAO' };

// campos da capa que o Phill le (LerCampos do Firenet.Ctes); as datas vao em aaaa-mm-dd.
const CAMPOS = [
    'CTE_CFOP', 'CTE_TIPOEMISSAO', 'CTE_FINALIDADE', 'CTE_TIPOSERVICO', 'CTE_MODAL', 'CTE_FORMAPAGTOSERVICO', 'CTE_VENDEDOR',
    'CTE_PAGOPOR', 'CTE_MOVIMENTAFINANCEIRO', 'CTE_COMISSAO', 'CTE_ENTREGADATA', 'CTE_ENTREGAHORA', 'CTE_ENTREGAHORAINICIAL',
    'CTE_ENTREGAHORAFINAL', 'CTE_CTEREFERENCIADO', 'CTE_INFOADICFISCO', 'CTE_OBSERVACOES', 'CTE_REFERENCIA', 'CTE_SERIE', 'CTE_SEGURO',
    'CTE_SEGUROAPOLICE', 'CTE_SEGURONOME', 'CTE_SEGUROAVERBACAO', 'CTE_SEGUROVALOR', 'CTE_REMETENTE', 'CTE_DESTINATARIO',
    'CTE_EXPEDIDOR', 'CTE_RECEBEDOR', 'CTE_TOMADOR', 'CTE_TOMADORCODIGO', 'CTE_PRODUTOPREDOM', 'CTE_CARGAOUTRASCARAC', 'CTE_CSTICMS',
    'CTE_ALIQICMS', 'CTE_ALIQICMSRED', 'CTE_BASEICMSRED', 'CTE_BASEICMSST', 'CTE_ALIQICMSST', 'CTE_TOTALICMSST',
    'CTE_VALORCREDITOICMS', 'CTE_VALORFRETE', 'CTE_VALOROUTROS', 'CTE_VALORSEGURO', 'CTE_DESCPORC', 'CTE_DESCVALOR',
    'CTE_ALIQTRIBUTOS', 'CTE_ALIQFCP', 'CTE_ALIQICMSINTER', 'CTE_ALIQICMSINTERPART', 'CTE_ALIQICMSUFFIM', 'CTE_CONDICAO',
    'CTE_FORMAPAGTO', 'CTE_DIAPREFERENCIAL', 'CTE_MOTORISTA', 'CTE_MOTORISTACPF', 'CTE_LOTACAO', 'CTE_CIOT', 'CTE_AEREOMINUTA',
    'CTE_AEREOTARIFACLASSE', 'CTE_AEREOOCA', 'CTE_AEREONOMEFILIAL', 'CTE_AEREOIATA', 'CTE_AEREOTARIFACODIGO',
    'CTE_AEREOTARIFAVALOR', 'CTE_AEREODIMENSAO', 'CTE_AEREOIMP',
];
const CAMPOS_DATA = [ 'CTE_DTEMISSAO', 'CTE_ENTREGADATAINICIAL', 'CTE_ENTREGADATAFINAL', 'CTE_AEREODTPREVISTA' ];

const statusCte = {
    A: { rotulo: 'ABERTO', cor: 'blue' },
    F: { rotulo: 'FINALIZADO', cor: 'green' },
    C: { rotulo: 'CANCELADO', cor: 'red' },
    I: { rotulo: 'INUTILIZADO', cor: 'orange' },
};

const badgeStatus = (status) => {
    const s = statusCte[status];
    return s ? <PettBadge variant={s.cor} contador={false}>{s.rotulo}</PettBadge> : (status ?? '');
};

const pesquisaVazia = {
    CTE_CODIGO: '',
    CTE_CHAVEACESSO: '',
    datainicial: formatarDataFb(primeiroDiaMes()),
    datafinal: formatarDataFb(ultimoDiaMes()),
    CTE_REMNOME: '',
    CTE_DESNOME: '',
    CTE_REFERENCIA: '',
    CTE_STATUS: 'T',
};

// padroes do TBCteAfterInsert do Firenet (o Phill grava os mesmos no inserir) + os da op parametros.
function cteNovo(p) {
    return {
        CTE_CODIGO: '',
        CTE_STATUS: 'A',
        CTE_DTEMISSAO: hoje,
        CTE_DTCADASTRO: hoje,
        CTE_CFOP: p.PAR_CFOPPADRAO || '',
        CTE_CFOPDESC: p.NAT_DESCRICAO || '',
        CTE_INFOADICFISCO: p.NAT_OBSERVACOES || '',
        CTE_MOVIMENTAFINANCEIRO: p.NAT_MOVIMENTAFINANCEIRO || 'S',
        CTE_CONDICAO: p.PAR_CONDICAOPADRAO || '',
        CPG_DESCRICAO: p.CPG_DESCRICAO || '',
        CTE_FORMAPAGTO: p.CPG_FORMAPAGTO || '',
        CTE_CSTICMS: p.PAR_CTE_CSTICMS ?? 0,
        ICM_DESCRICAO: p.ICM_DESCRICAO || '',
        CTE_MODELO: p.PAR_CTEMODELO || 57,
        CTE_SERIE: p.PAR_CTESERIE ?? 0,
        CTE_ALIQTRIBUTOS: p.PAR_CTEALIQTRIBUTOS ?? 0,
        CTE_VENDEDOR: p.VEN_CODIGO || '',
        VEN_NOME: p.VEN_NOME || '',
        CTE_COMISSAO: 0,
        CTE_TIPOEMISSAO: '1 - NORMAL',
        CTE_FINALIDADE: '0 - CTE NORMAL',
        CTE_TIPOSERVICO: '0 - NORMAL',
        CTE_MODAL: '01 - RODOVIARIO',
        CTE_FORMAPAGTOSERVICO: '0 - PAGO',
        CTE_PAGOPOR: 'R',
        CTE_ENTREGADATA: '0 - SEM DATA DEFINIDA',
        CTE_ENTREGAHORA: '0 - SEM HORA DEFINIDA',
        CTE_ENTREGADATAINICIAL: '', CTE_ENTREGADATAFINAL: '', CTE_ENTREGAHORAINICIAL: '', CTE_ENTREGAHORAFINAL: '',
        CTE_SEGURO: '0 - REMETENTE',
        CTE_SEGURONOME: '', CTE_SEGUROAPOLICE: '', CTE_SEGUROAVERBACAO: '', CTE_SEGUROVALOR: 0,
        CTE_TOMADOR: '0 - REMETENTE',
        CTE_REMETENTE: '', CTE_REMNOME: '', CTE_DESTINATARIO: '', CTE_DESNOME: '', CTE_EXPEDIDOR: '', CTE_EXPNOME: '',
        CTE_RECEBEDOR: '', CTE_RECNOME: '', CTE_TOMADORCODIGO: '', CTE_TOMADORNOME: '',
        CTE_LOTACAO: '1 - SIM',
        CTE_CIOT: '', CTE_MOTORISTA: '', CTE_MOTORISTACPF: '',
        CTE_AEREOIMP: 'NOR',
        CTE_AEREODIMENSAO: '0000X0000X0000',
        CTE_AEREOTARIFACLASSE: 'M - TARIFA MINIMA',
        CTE_AEREOTARIFAVALOR: 0, CTE_AEREOMINUTA: '', CTE_AEREOOCA: '', CTE_AEREODTPREVISTA: '', CTE_AEREONOMEFILIAL: '',
        CTE_AEREOIATA: '', CTE_AEREOTARIFACODIGO: '',
        CTE_ALIQICMS: 0, CTE_ALIQICMSRED: 0, CTE_BASEICMSRED: 0, CTE_BASEICMSST: 0, CTE_ALIQICMSST: 0, CTE_TOTALICMSST: 0,
        CTE_VALORCREDITOICMS: 0, CTE_ALIQFCP: 0, CTE_ALIQICMSINTER: 0, CTE_ALIQICMSINTERPART: 60, CTE_ALIQICMSUFFIM: 0,
        CTE_VALORFRETE: 0, CTE_VALORSEGURO: 0, CTE_VALOROUTROS: 0, CTE_DESCPORC: 0, CTE_DESCVALOR: 0, CTE_DIAPREFERENCIAL: 0,
        CTE_PRODUTOPREDOM: '', CTE_CARGAOUTRASCARAC: '', CTE_CTEREFERENCIADO: '', CTE_OBSERVACOES: '', CTE_REFERENCIA: '',
        NOTAS: [], CARGA: [], VEICULOS: [],
    };
}

function Ctes() {
    const { logout, empresaSelecionada } = useContext(AuthContext);
    const { id } = useParams();
    const navigate = useNavigate();
    const { localizar, selecionar } = useLocalizar();
    const { listagem, carregando: carregandoLista, carregarMais, final, listar, erro } = useListagem(ENDPOINT, 'Ctes listar', logout);
    const { pesquisa, setPesquisa, carregarPesquisa, gravarPesquisa } = usePesquisaSalva('Ctes', pesquisaVazia);
    const [ operacao, setOperacao ] = useState('');
    const [ cte, setCte ] = useState(cteNovo({}));
    const [ cteOri, setCteOri ] = useState({});
    const [ carregando, setCarregando ] = useState(false);
    const [ homologacao, setHomologacao ] = useState(false); // PAR_TIPOAMBIENTECTE = 2
    const [ showLoc, setShowLoc ] = useState('');             // localizador aberto
    const [ notaModal, setNotaModal ] = useState(null);       // { nota } com o CtesNotas aberto (nota null = incluir)
    const [ carga, setCarga ] = useState({ CCG_UNIDADEMEDIDA: '01 - KG', CCG_TIPOMEDIDA: '', CCG_QUANTIDADE: 0 });
    const [ showRelatorios, setShowRelatorios ] = useState(false);
    const [ showArquivos, setShowArquivos ] = useState(false);
    const [ showZipar, setShowZipar ] = useState(false);
    const [ showReceber, setShowReceber ] = useState(false);
    const [ retornoSefaz, setRetornoSefaz ] = useState(null);   // { titulo, texto }
    const [ justificativa, setJustificativa ] = useState(null); // { op: 'cancelar' | 'inutilizar', TEXTO }
    const [ recebido, setRecebido ] = useState(null);           // { CTE_RECEBIDODATA, CTE_RECEBIDOPOR }
    const [ envioEmail, setEnvioEmail ] = useState(null);       // { inicial, anexos }

    const disableFields = !(operacao==="inserir" || operacao==="atualizar");
    const visualizando = operacao==="visualizar";
    // Depois de autorizado (protocolo), finalizado, cancelado ou inutilizado, o CT-e nao pode mais ser alterado.
    const cteAberto = cte.CTE_STATUS==="A" && !cte.CTE_PROTOCOLO;
    const editavel = visualizando && cteAberto;
    const modal = String(cte.CTE_MODAL ?? '').substring(0, 2);

    // /ctes/:id abre o CT-e direto.
    useEffect(() => {
        if (Number(id) > 0) visualizar(id); else { setOperacao('listar'); listar(carregarPesquisa(), true); }
        //eslint-disable-next-line
    },[id]);

    // ambiente do CT-e (PAR_TIPOAMBIENTECTE: 1 producao, 2 homologacao).
    useEffect(() => {
        chamar('parametros')
            .then(data => setHomologacao(String(data.msg.PAR_TIPOAMBIENTECTE ?? '').trim().charAt(0)==='2'))
            .catch(error => tratarCatch('Ctes ambiente', error, logout));
        //eslint-disable-next-line
    },[empresaSelecionada.value]);

    async function chamar(op, extras = {}) {
        const formData = new FormData();
        formData.set('op', op);
        formData.set('empresa', empresaSelecionada.value);
        for (const campo in extras) formData.set(campo, extras[campo] ?? '');
        const response = await Api.post(ENDPOINT, formData);
        if (response.data.erro==='S') throw response;
        return response.data;
    }

    function pesquisar() {
        setOperacao('listar');
        gravarPesquisa(pesquisa);
        listar(pesquisa, true);
    }

    function reset() {
        setPesquisa(pesquisaVazia);
        gravarPesquisa(pesquisaVazia);
        listar(pesquisaVazia, true);
    }

    async function getRegistro(codigo) {
        setCarregando(true);
        try {
            const data = await chamar('visualizar', { CTE_CODIGO: codigo });
            setCte(data.msg);
        } catch (error) {
            setOperacao('listar');
            tratarCatch('Ctes visualizar', error, logout);
        }
        setCarregando(false);
    }

    function visualizar(codigo) {
        setOperacao('visualizar');
        getRegistro(codigo);
    }

    async function novo() {
        try {
            const data = await chamar('parametros');
            setCte(cteNovo(data.msg));
            setOperacao('inserir');
        } catch (error) {
            tratarCatch('Ctes parametros', error, logout);
        }
    }

    function editar() {
        setCteOri(cte);
        setOperacao('atualizar');
    }

    function cancelarEdicao() {
        setCte(cteOri);
        setOperacao('visualizar');
    }

    async function salvar() {
        const extras = { CTE_CODIGO: cte.CTE_CODIGO };
        CAMPOS.forEach(campo => extras[campo] = cte[campo] ?? '');
        CAMPOS_DATA.forEach(campo => extras[campo] = cte[campo] ? formatarDataFb(cte[campo]) : '');
        try {
            const data = await chamar(operacao, extras);
            PettMensagem.sucesso('Yessss!', operacao==="inserir" ? 'CT-e ' + data.msg.CTE_CODIGO + ' cadastrado com sucesso.' : 'CT-e atualizado com sucesso.');
            setCte(data.msg);
            setOperacao('visualizar');
        } catch (error) {
            tratarCatch('Ctes salvar', error, logout);
        }
    }

    async function excluir() {
        if (!await PettMensagem.confirmar('Excluir o CT-e?', 'O CT-e ' + cte.CTE_CODIGO + ' será eliminado, com as notas, a carga e os veículos.')) return;
        try {
            await chamar('excluir', { CTE_CODIGO: cte.CTE_CODIGO });
            PettMensagem.sucesso('Yessss!', 'CT-e eliminado.');
            pesquisar();
        } catch (error) {
            tratarCatch('Ctes excluir', error, logout);
        }
    }

    function fecharLoc(data, mapa) {
        selecionar(data, setCte, mapa);
        setShowLoc('');
    }

    // ###### NOTAS, CARGA E VEICULOS (gravados na hora; as ops devolvem o CT-e) ######

    async function operacaoItens(op, extras, pergunta) {
        if (pergunta && !await PettMensagem.confirmar('Confirma?', pergunta)) return false;
        try {
            const data = await chamar(op, { CTE_CODIGO: cte.CTE_CODIGO, ...extras });
            setCte(data.msg);
            return true;
        } catch (error) {
            tratarCatch('Ctes ' + op, error, logout);
            return false;
        }
    }

    async function incluirCarga() {
        if (await operacaoItens('cargainserir', carga)) setCarga({ CCG_UNIDADEMEDIDA: '01 - KG', CCG_TIPOMEDIDA: '', CCG_QUANTIDADE: 0 });
    }

    function veiculoSelecionado(data) {
        setShowLoc('');
        if (data?.LOC) operacaoItens('veiculoinserir', { FRO_CODIGO: data.FRO_CODIGO });
    }

    // ###### SEFAZ ######

    // chama a op com a mensagem de espera; erro vai para o tratarCatch e devolve null.
    async function operacaoSefaz(op, espera, extras = {}) {
        PettMensagem.carregando('Processando...', espera);
        try {
            const data = await chamar(op, { CTE_CODIGO: cte.CTE_CODIGO, ...extras });
            PettMensagem.fechar();
            return data.msg;
        } catch (error) {
            PettMensagem.fechar();
            tratarCatch('Ctes ' + op, error, logout);
            return null;
        }
    }

    async function transmitir() {
        if (!await PettMensagem.confirmar('Transmitir o CT-e?', 'O CT-e ' + cte.CTE_CODIGO + ' será enviado para a SEFAZ.')) return;
        const r = await operacaoSefaz('enviar', 'Enviando o CT-e para a SEFAZ...');
        if (!r) return;
        if (r.CTE) setCte(r.CTE);
        const linhas = [ 'Retorno: ' + r.CSTAT + ' - ' + r.MOTIVO ];
        if (r.PROTOCOLO) linhas.push('Protocolo: ' + r.PROTOCOLO, 'Data/hora: ' + r.PROTOCOLODH);
        setRetornoSefaz({ titulo: r.AUTORIZADA==='S' ? 'CT-e autorizado' : 'CT-e não autorizado', texto: linhas.join('\n') });
    }

    async function finalizar() {
        if (!await PettMensagem.confirmar('Finalizar o CT-e?', 'O CT-e ' + cte.CTE_CODIGO + ' será finalizado e as contas a receber serão geradas.')) return;
        const r = await operacaoSefaz('finalizar', 'Finalizando o CT-e...');
        if (!r) return;
        setCte(r.CTE);
        setRetornoSefaz({ titulo: 'CT-e ' + cte.CTE_CODIGO + ' finalizado', texto: r.LOG });
    }

    async function consultar() {
        const r = await operacaoSefaz('consultar', 'Consultando o CT-e na SEFAZ...');
        if (!r) return;
        const linhas = [ r.CODIGO + ' - ' + r.MOTIVO ];
        if (r.PROTOCOLO) linhas.push('', 'Protocolo: ' + r.PROTOCOLO, 'Data/hora: ' + r.PROTOCOLODH);
        setRetornoSefaz({ titulo: 'Consulta do CT-e ' + cte.CTE_CODIGO, texto: linhas.join('\n') });
    }

    async function recriarProcCte() {
        const r = await operacaoSefaz('recriarproccte', 'Buscando o protocolo na SEFAZ...');
        if (!r) return;
        if (r.CTE) setCte(r.CTE);
        setRetornoSefaz({ titulo: 'XML procCTe', texto: 'Mensagem retorno: ' + r.MOTIVO + (r.PROTOCOLO ? '\nProtocolo: ' + r.PROTOCOLO : '') });
    }

    // CancelarCTe1Click: com o protocolo de cancelamento ja gravado (o estorno falhou antes), o Phill so refaz o estorno.
    async function cancelar() {
        if (cte.CTE_PROTOCOLOCANC) {
            if (await PettMensagem.confirmar('Refazer o estorno?', 'O CT-e ' + cte.CTE_CODIGO + ' já foi cancelado na SEFAZ. O estorno das contas a receber será refeito.'))
                confirmarSefaz('cancelar', {});
            return;
        }
        setJustificativa({ op: 'cancelar', TEXTO: '' });
    }

    async function confirmarSefaz(op, extras) {
        const r = await operacaoSefaz(op, op==='cancelar' ? 'Cancelando o CT-e...' : 'Inutilizando o CT-e na SEFAZ...', extras);
        if (!r) return false;
        if (r.CTE) setCte(r.CTE);
        const linhas = [ (r.CSTAT ?? r.CODIGO) + ' - ' + r.MOTIVO ];
        if (r.LOG) linhas.push('', r.LOG);
        const ok = op==='cancelar' ? r.CANCELADO==='S' : r.INUTILIZADO==='S';
        setRetornoSefaz({ titulo: 'CT-e ' + cte.CTE_CODIGO + (ok ? (op==='cancelar' ? ' cancelado' : ' inutilizado') : ': retorno da SEFAZ'), texto: linhas.join('\n') });
        return true;
    }

    async function confirmarJustificativa() {
        const texto = String(justificativa.TEXTO ?? '').replace(/\s+/g, ' ').trim();
        if (texto.length < 15) { PettMensagem.aviso('Ooops!', 'Informe a justificativa com no mínimo 15 caracteres.'); return; }
        if (await confirmarSefaz(justificativa.op, { JUSTIFICATIVA: texto })) setJustificativa(null);
    }

    async function statusServico() {
        PettMensagem.carregando('Consultando a SEFAZ...');
        try {
            const data = await chamar('statusservico');
            PettMensagem.fechar();
            PettMensagem.info('Status do serviço', data.msg.CODIGO + ' - ' + data.msg.MOTIVO);
        } catch (error) {
            PettMensagem.fechar();
            tratarCatch('Ctes statusservico', error, logout);
        }
    }

    // ###### FUNCOES ######

    async function recriarChave() {
        if (!await PettMensagem.confirmar('Recriar chave de acesso?', 'A chave de acesso do CT-e ' + cte.CTE_CODIGO + ' será criada de novo com a data de emissão, a série, o modelo e o tipo de emissão atuais.')) return;
        if (await operacaoItens('recriarchave', {})) PettMensagem.sucesso('Yessss!', 'Chave de acesso recriada.');
    }

    async function gravarRecebido() {
        const ok = await operacaoItens('recebido', {
            CTE_RECEBIDODATA: recebido.CTE_RECEBIDODATA ? formatarDataFb(recebido.CTE_RECEBIDODATA) : '',
            CTE_RECEBIDOPOR: recebido.CTE_RECEBIDOPOR ?? '',
        });
        if (ok) setRecebido(null);
    }

    // DACTE (op dacte): abre o PDF ou baixa.
    async function dacte(baixar) {
        PettMensagem.carregando('Processando...', 'Gerando o DACTE...');
        try {
            const data = await chamar('dacte', { CTE_CODIGO: cte.CTE_CODIGO });
            PettMensagem.fechar();
            if (baixar) baixarBase64(data.msg, 'CTe-' + cte.CTE_CODIGO + '.pdf', 'application/pdf');
            else pdfViewer(data.msg);
        } catch (error) {
            PettMensagem.fechar();
            tratarCatch('Ctes dacte', error, logout);
        }
    }

    async function baixarZip() {
        PettMensagem.carregando('Processando...', 'Gerando o ZIP dos XMLs...');
        try {
            const data = await chamar('zip', { CTE_CODIGO: cte.CTE_CODIGO });
            PettMensagem.fechar();
            baixarBase64(data.msg.ARQUIVO, data.msg.NOME, 'application/zip');
        } catch (error) {
            PettMensagem.fechar();
            tratarCatch('Ctes zip', error, logout);
        }
    }

    // EnviarCTePorEmail1Click: o procCTe e o DACTE anexados.
    async function enviarEmail() {
        PettMensagem.carregando('Processando...', 'Preparando o e-mail com o DACTE e o XML...');
        try {
            const data = await chamar('email', { CTE_CODIGO: cte.CTE_CODIGO });
            PettMensagem.fechar();
            const anexos = (data.msg.ANEXOS ?? []).map(a => new File([base64ParaBytes(a.ARQUIVO)], a.NOME, { type: a.TIPO }));
            setEnvioEmail({ inicial: data.msg.EMAIL, anexos });
        } catch (error) {
            PettMensagem.fechar();
            tratarCatch('Ctes email', error, logout);
        }
    }

    const menuImprimir = [
        { rotulo: 'DACTE', onClick: () => dacte(false) },
        { rotulo: 'Baixar PDF do DACTE', onClick: () => dacte(true) },
    ];

    const menuEnviar = [
        { rotulo: 'CT-e por e-mail', onClick: enviarEmail, disabled: !(cte.CTE_PROTOCOLO && cte.CTE_STATUS==="F") },
    ];

    const menuSefaz = [
        { rotulo: 'Consultar CT-e na SEFAZ', onClick: consultar, disabled: !cte.CTE_CHAVEACESSO },
        { divisor: true },
        { rotulo: 'Cancelar CT-e', onClick: cancelar, disabled: cte.CTE_STATUS!=="F" },
        { rotulo: 'Inutilizar CT-e', onClick: () => setJustificativa({ op: 'inutilizar', TEXTO: '' }), disabled: !(cteAberto && cte.CTE_CHAVEACESSO) },
    ];

    const menuXml = [
        { rotulo: 'Arquivos XML do CT-e', onClick: () => setShowArquivos(true) },
        { rotulo: 'Baixar ZIP dos XMLs do CT-e', onClick: baixarZip, disabled: cte.CTE_STATUS==="A" },
        { rotulo: 'Recriar XML procCTe', onClick: recriarProcCte, disabled: !cte.CTE_CHAVEACESSO },
    ];

    const menuFuncoes = [
        { rotulo: 'Recriar chave de acesso', onClick: recriarChave, disabled: !cteAberto },
        { rotulo: 'Informar dados de recebimento', onClick: () => setRecebido({ CTE_RECEBIDODATA: cte.CTE_RECEBIDODATA || hoje, CTE_RECEBIDOPOR: cte.CTE_RECEBIDOPOR || '' }) },
        { divisor: true },
        { rotulo: 'Localizar o CT-e no contas a receber', onClick: () => setShowReceber(true), disabled: cte.CTE_STATUS==="A" },
    ];

    const menuUtilitarios = [
        { rotulo: 'Inutilização de faixa de CT-e', onClick: () => navigate('/ctesinutilizados') },
        { rotulo: 'Zipar arquivos XML', onClick: () => setShowZipar(true) },
        { rotulo: 'Consultar status do serviço', onClick: statusServico },
    ];

    return <>
        <BarraSuperior />
        <BarraOpcoes titulo="Conhecimentos de Transporte Eletrônicos" linkBack="/">
            <PettButton caption="Localizar"   icone="search"          click={pesquisar}       condicional={visualizando}/>
            <PettButton caption="Novo"        icone="plus"            click={novo}            condicional={visualizando || operacao==="listar"}/>
            <PettButton caption="Editar"      icone="pencil"          click={editar}          condicional={editavel}/>
            <PettButton caption="Excluir"     icone="minus"           click={excluir}         condicional={editavel}/>
            <PettButton caption="Salvar"      icone="checkmark"       click={salvar}          condicional={!disableFields}/>
            <PettButton caption="Cancelar"    icone="cancel"          click={pesquisar}       condicional={operacao==="inserir"}/>
            <PettButton caption="Cancelar"    icone="cancel"          click={cancelarEdicao}  condicional={operacao==="atualizar"}/>
            <PettButton caption="Transmitir"  icone="upload_to_cloud" click={transmitir}      condicional={editavel}/>
            <PettButton caption="Finalizar"   icone="done"            click={finalizar}       condicional={visualizando && cte.CTE_STATUS==="A" && !!cte.CTE_PROTOCOLO}/>
            <PettButton caption="Imprimir"    icone="print"           menu={menuImprimir}     condicional={visualizando}/>
            <PettButton caption="Relatórios"  icone="print"           click={() => setShowRelatorios(true)} condicional={visualizando || operacao==="listar"}/>
            <PettButton caption="Enviar"      icone="paper_plane"     menu={menuEnviar}       condicional={visualizando}/>
            <PettButton caption="SEFAZ"       icone="nfe"             menu={menuSefaz}        condicional={visualizando}/>
            <PettButton caption="XML"         icone="folder"          menu={menuXml}          condicional={visualizando}/>
            <PettButton caption="Funções"     icone="menu"            menu={menuFuncoes}      condicional={visualizando}/>
            <PettButton caption="Utilitários" icone="gear"            menu={menuUtilitarios}  condicional={visualizando || operacao==="listar"}/>
            <AtualizadoPor usuario={cte.CTE_USUARIO} data={cte.CTE_DTATUALIZACAO} hora={cte.CTE_HRATUALIZACAO} condicional={visualizando}/>
        </BarraOpcoes>

        <PettIf condicional={homologacao}>
            <div className="container-fluid pt-3">
                <PettAlert variant="orange" titulo="Ambiente de homologação">
                    O CT-e está configurado para o ambiente de homologação (testes): os conhecimentos transmitidos não têm valor fiscal.
                </PettAlert>
            </div>
        </PettIf>

        <PettIf condicional={operacao==="inserir" || operacao==="atualizar" || visualizando}>
            <ColunaCentral left="false" right="false" className="container-fluid pt-3">
                <Loading status={carregando}/>
                <PettIf condicional={!carregando}>
                    <div className="row g-1">
                        <div className="col-lg-2 col-md-4 col-sm-6 fs-6">Número: <span className="fw-bold">{cte.CTE_CODIGO}</span></div>
                        <div className="col-lg-2 col-md-4 col-sm-6 fs-6">Emissão: <span className="fw-bold">{formatarDataStr(cte.CTE_DTEMISSAO)}</span></div>
                        <div className="col-lg-2 col-md-4 col-sm-6 fs-6">Status: {badgeStatus(cte.CTE_STATUS)}</div>
                        <div className="col-lg-2 col-md-4 col-sm-6 fs-6">Mov. Financeiro: <span className="fw-bold">{cte.CTE_MOVIMENTAFINANCEIRO==='S' ? 'SIM' : 'NÃO'}</span></div>
                        <div className="col-lg-2 col-md-4 col-sm-6 fs-6">Valor Total: <span className="fw-bold text-primary">{formatarMoedaStr(cte.CTE_VALORTOTAL)}</span></div>
                        <div className="col-lg-2 col-md-4 col-sm-6 fs-6">Qtde CCe: <span className="fw-bold">{cte.CTE_TOTALCCE}</span></div>
                        <div className="col-12 fs-6 small">Chave de acesso: <span className="fw-bold">{cte.CTE_CHAVEACESSO}</span></div>
                    </div>
                    <PettIf condicional={visualizando && !cteAberto}>
                        <div className="small mt-1">{cte.CTE_STATUS==="A" ? 'Este CT-e já foi autorizado e não pode ser alterado: proceda com a finalização.' : 'Este CT-e não está em aberto.'}</div>
                    </PettIf>

                    <PettTab className="mb-5 mt-3">
                        <PettTabPanel header="Geral">
                            <div className="row g-1 mb-1">
                                <PettFieldDate size="col-lg-2 col-md-3 col-sm-6" label="DATA EMISSÃO" name="CTE_DTEMISSAO" value={cte.CTE_DTEMISSAO} set={setCte} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldText size="col-lg-1 col-md-2 col-sm-3" label="MODELO" name="CTE_MODELO" value={cte.CTE_MODELO} readOnly disabled/>
                                <PettFieldText size="col-lg-1 col-md-2 col-sm-3" label="SÉRIE" name="CTE_SERIE" value={cte.CTE_SERIE} set={setCte} keyfilter="int" length={3} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldDrop size="col-lg-3 col-md-5 col-sm-12" label="TIPO EMISSÃO" name="CTE_TIPOEMISSAO" value={cte.CTE_TIPOEMISSAO} set={setCte} options={selectTipoEmissaoCte} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldDrop size="col-lg-3 col-md-6 col-sm-12" label="FINALIDADE" name="CTE_FINALIDADE" value={cte.CTE_FINALIDADE} set={setCte} options={selectFinalidadeCte} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldText size="col-lg-2 col-md-6 col-sm-12" label="REFERÊNCIA" name="CTE_REFERENCIA" value={cte.CTE_REFERENCIA} set={setCte} length={20} readOnly={disableFields} disabled={disableFields}/>
                            </div>
                            <div className="row g-1 mb-1">
                                <PettFieldDrop size="col-lg-3 col-md-6 col-sm-12" label="TIPO SERVIÇO" name="CTE_TIPOSERVICO" value={cte.CTE_TIPOSERVICO} set={setCte} options={selectTipoServicoCte} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldDrop size="col-lg-3 col-md-6 col-sm-12" label="MODAL" name="CTE_MODAL" value={cte.CTE_MODAL} set={setCte} options={selectModalCte} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldDrop size="col-lg-2 col-md-4 col-sm-6" label="FORMA PAGTO SERVIÇO" name="CTE_FORMAPAGTOSERVICO" value={cte.CTE_FORMAPAGTOSERVICO} set={setCte} options={selectFormaPagtoServico} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldDrop size="col-lg-2 col-md-4 col-sm-6" label="PAGO POR" name="CTE_PAGOPOR" value={cte.CTE_PAGOPOR} set={setCte} options={selectPagoPor} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldDrop size="col-lg-2 col-md-4 col-sm-6" label="MOV. FINANCEIRO" name="CTE_MOVIMENTAFINANCEIRO" value={cte.CTE_MOVIMENTAFINANCEIRO} set={setCte} options={selectSimNao} readOnly={disableFields} disabled={disableFields}/>
                            </div>
                            <div className="row g-1 mb-1">
                                <PettFieldLoc size="col-lg-2 col-md-3 col-sm-4" label="CFOP" name="CTE_CFOP" value={cte.CTE_CFOP} set={setCte} keyfilter="int" onClick={() => setShowLoc('cfop')} onBlur={(e) => localizar(NATUREZAS, e.target.value, setCte, mapaNaturezas)} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldText size="col-lg-4 col-md-9 col-sm-8" label="DESCRIÇÃO CFOP" name="CTE_CFOPDESC" value={cte.CTE_CFOPDESC} readOnly disabled/>
                                <PettFieldLoc size="col-lg-2 col-md-3 col-sm-4" label="VENDEDOR" name="CTE_VENDEDOR" value={cte.CTE_VENDEDOR} set={setCte} keyfilter="int" onClick={() => setShowLoc('vendedor')} onBlur={(e) => localizar(VENDEDORES, e.target.value, setCte, mapaVendedores)} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldText size="col-lg-3 col-md-6 col-sm-8" label="NOME VENDEDOR" name="VEN_NOME" value={cte.VEN_NOME} readOnly disabled/>
                                <PettFieldFloat size="col-lg-1 col-md-3 col-sm-4" label="COMISSÃO %" name="CTE_COMISSAO" value={cte.CTE_COMISSAO} set={setCte} readOnly={disableFields} disabled={disableFields}/>
                            </div>
                            <strong>Previsão de entrega</strong>
                            <div className="row g-1 mb-1 pt-1">
                                <PettFieldDrop size="col-lg-3 col-md-6 col-sm-12" label="DATA" name="CTE_ENTREGADATA" value={cte.CTE_ENTREGADATA} set={setCte} options={selectEntregaData} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldDate size="col-lg-2 col-md-3 col-sm-6" label="DATA INICIAL" name="CTE_ENTREGADATAINICIAL" value={cte.CTE_ENTREGADATAINICIAL} set={setCte} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldDate size="col-lg-2 col-md-3 col-sm-6" label="DATA FINAL" name="CTE_ENTREGADATAFINAL" value={cte.CTE_ENTREGADATAFINAL} set={setCte} readOnly={disableFields} disabled={disableFields}/>
                            </div>
                            <div className="row g-1 mb-1">
                                <PettFieldDrop size="col-lg-3 col-md-6 col-sm-12" label="HORA" name="CTE_ENTREGAHORA" value={cte.CTE_ENTREGAHORA} set={setCte} options={selectEntregaHora} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldMask size="col-lg-2 col-md-3 col-sm-6" label="HORA INICIAL" name="CTE_ENTREGAHORAINICIAL" value={cte.CTE_ENTREGAHORAINICIAL} set={setCte} mask="99:99:99" readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldMask size="col-lg-2 col-md-3 col-sm-6" label="HORA FINAL" name="CTE_ENTREGAHORAFINAL" value={cte.CTE_ENTREGAHORAFINAL} set={setCte} mask="99:99:99" readOnly={disableFields} disabled={disableFields}/>
                            </div>
                            <strong>Seguro</strong>
                            <div className="row g-1 mb-1 pt-1">
                                <PettFieldDrop size="col-lg-3 col-md-6 col-sm-12" label="RESPONSÁVEL" name="CTE_SEGURO" value={cte.CTE_SEGURO} set={setCte} options={selectSeguroCte} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldText size="col-lg-3 col-md-6 col-sm-12" label="SEGURADORA" name="CTE_SEGURONOME" value={cte.CTE_SEGURONOME} set={setCte} length={30} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldText size="col-lg-2 col-md-4 col-sm-6" label="APÓLICE" name="CTE_SEGUROAPOLICE" value={cte.CTE_SEGUROAPOLICE} set={setCte} length={20} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldText size="col-lg-2 col-md-4 col-sm-6" label="AVERBAÇÃO" name="CTE_SEGUROAVERBACAO" value={cte.CTE_SEGUROAVERBACAO} set={setCte} length={40} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="VALOR DA CARGA" name="CTE_SEGUROVALOR" value={cte.CTE_SEGUROVALOR} set={setCte} readOnly={disableFields} disabled={disableFields}/>
                            </div>
                        </PettTabPanel>

                        <PettTabPanel header="Participantes">
                            <div className="small mb-2">Os dados dos participantes são copiados do cadastro do cliente ao salvar. Expedidor e recebedor vazios recebem o remetente e o destinatário.</div>
                            <div className="row g-1 mb-1">
                                <PettFieldLoc size="col-lg-2 col-md-3 col-sm-4" label="REMETENTE" name="CTE_REMETENTE" value={cte.CTE_REMETENTE} set={setCte} keyfilter="int" onClick={() => setShowLoc('remetente')} onBlur={(e) => localizar(CLIENTES, e.target.value, setCte, mapaRemetentes)} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldText size="col-lg-4 col-md-9 col-sm-8" label="NOME REMETENTE" name="CTE_REMNOME" value={cte.CTE_REMNOME} readOnly disabled/>
                                <PettFieldText size="col-lg-2 col-md-4 col-sm-6" label="CNPJ/CPF" name="CTE_REMCNPJ" value={cte.CTE_REMCNPJ || cte.CTE_REMCPF} readOnly disabled/>
                                <PettFieldText size="col-lg-3 col-md-6 col-sm-6" label="CIDADE" name="CTE_REMCIDADE" value={cte.CTE_REMCIDADE} readOnly disabled/>
                                <PettFieldText size="col-lg-1 col-md-2 col-sm-6" label="UF" name="CTE_REMESTADO" value={cte.CTE_REMESTADO} readOnly disabled/>
                            </div>
                            <div className="row g-1 mb-1">
                                <PettFieldLoc size="col-lg-2 col-md-3 col-sm-4" label="DESTINATÁRIO" name="CTE_DESTINATARIO" value={cte.CTE_DESTINATARIO} set={setCte} keyfilter="int" onClick={() => setShowLoc('destinatario')} onBlur={(e) => localizar(CLIENTES, e.target.value, setCte, mapaDestinatarios)} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldText size="col-lg-4 col-md-9 col-sm-8" label="NOME DESTINATÁRIO" name="CTE_DESNOME" value={cte.CTE_DESNOME} readOnly disabled/>
                                <PettFieldText size="col-lg-2 col-md-4 col-sm-6" label="CNPJ/CPF" name="CTE_DESCNPJ" value={cte.CTE_DESCNPJ || cte.CTE_DESCPF} readOnly disabled/>
                                <PettFieldText size="col-lg-3 col-md-6 col-sm-6" label="CIDADE" name="CTE_DESCIDADE" value={cte.CTE_DESCIDADE} readOnly disabled/>
                                <PettFieldText size="col-lg-1 col-md-2 col-sm-6" label="UF" name="CTE_DESESTADO" value={cte.CTE_DESESTADO} readOnly disabled/>
                            </div>
                            <div className="row g-1 mb-1">
                                <PettFieldLoc size="col-lg-2 col-md-3 col-sm-4" label="EXPEDIDOR" name="CTE_EXPEDIDOR" value={cte.CTE_EXPEDIDOR} set={setCte} keyfilter="int" onClick={() => setShowLoc('expedidor')} onBlur={(e) => localizar(CLIENTES, e.target.value, setCte, mapaExpedidores)} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldText size="col-lg-4 col-md-9 col-sm-8" label="NOME EXPEDIDOR" name="CTE_EXPNOME" value={cte.CTE_EXPNOME} readOnly disabled/>
                                <PettFieldText size="col-lg-2 col-md-4 col-sm-6" label="CNPJ/CPF" name="CTE_EXPCNPJ" value={cte.CTE_EXPCNPJ || cte.CTE_EXPCPF} readOnly disabled/>
                                <PettFieldText size="col-lg-3 col-md-6 col-sm-6" label="CIDADE" name="CTE_EXPCIDADE" value={cte.CTE_EXPCIDADE} readOnly disabled/>
                                <PettFieldText size="col-lg-1 col-md-2 col-sm-6" label="UF" name="CTE_EXPESTADO" value={cte.CTE_EXPESTADO} readOnly disabled/>
                            </div>
                            <div className="row g-1 mb-1">
                                <PettFieldLoc size="col-lg-2 col-md-3 col-sm-4" label="RECEBEDOR" name="CTE_RECEBEDOR" value={cte.CTE_RECEBEDOR} set={setCte} keyfilter="int" onClick={() => setShowLoc('recebedor')} onBlur={(e) => localizar(CLIENTES, e.target.value, setCte, mapaRecebedores)} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldText size="col-lg-4 col-md-9 col-sm-8" label="NOME RECEBEDOR" name="CTE_RECNOME" value={cte.CTE_RECNOME} readOnly disabled/>
                                <PettFieldText size="col-lg-2 col-md-4 col-sm-6" label="CNPJ/CPF" name="CTE_RECCNPJ" value={cte.CTE_RECCNPJ || cte.CTE_RECCPF} readOnly disabled/>
                                <PettFieldText size="col-lg-3 col-md-6 col-sm-6" label="CIDADE" name="CTE_RECCIDADE" value={cte.CTE_RECCIDADE} readOnly disabled/>
                                <PettFieldText size="col-lg-1 col-md-2 col-sm-6" label="UF" name="CTE_RECESTADO" value={cte.CTE_RECESTADO} readOnly disabled/>
                            </div>
                            <strong>Tomador do serviço</strong>
                            <div className="row g-1 mb-1 pt-1">
                                <PettFieldDrop size="col-lg-2 col-md-4 col-sm-12" label="TOMADOR" name="CTE_TOMADOR" value={cte.CTE_TOMADOR} set={setCte} options={selectTomadorCte} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldLoc size="col-lg-2 col-md-3 col-sm-4" label="CLIENTE TOMADOR" name="CTE_TOMADORCODIGO" value={cte.CTE_TOMADORCODIGO} set={setCte} keyfilter="int" onClick={() => setShowLoc('tomador')} onBlur={(e) => localizar(CLIENTES, e.target.value, setCte, mapaTomadores)} readOnly={disableFields || cte.CTE_TOMADOR!=='4 - OUTROS'} disabled={disableFields || cte.CTE_TOMADOR!=='4 - OUTROS'}/>
                                <PettFieldText size="col-lg-4 col-md-5 col-sm-8" label="NOME TOMADOR" name="CTE_TOMADORNOME" value={cte.CTE_TOMADORNOME} readOnly disabled/>
                                <PettFieldText size="col-lg-3 col-md-6 col-sm-6" label="CIDADE" name="CTE_TOMADORCIDADE" value={cte.CTE_TOMADORCIDADE} readOnly disabled/>
                                <PettFieldText size="col-lg-1 col-md-2 col-sm-6" label="UF" name="CTE_TOMADORESTADO" value={cte.CTE_TOMADORESTADO} readOnly disabled/>
                            </div>
                            <div className="small">O cliente tomador só é usado com o tomador 4 - OUTROS.</div>
                        </PettTabPanel>

                        <PettTabPanel header="Notas">
                            <div className="box shadow-sm">
                                <PettIf condicional={editavel}>
                                    <div className="d-flex flex-wrap align-items-center gap-1">
                                        <PettButton caption="Incluir Nota" icone="plus" click={() => setNotaModal({ nota: null })}/>
                                        <PettButton caption="Excluir Todas" icone="trash_can" condicional={(cte.NOTAS ?? []).length > 0}
                                            click={() => operacaoItens('notasexcluir', {}, 'Eliminar todas as notas deste CT-e?')}/>
                                    </div>
                                </PettIf>
                                <PettIf condicional={!editavel}>
                                    <span className="ms-2 small">{operacao==="visualizar" ? 'O CT-e não pode ser alterado.' : 'Salve o CT-e para incluir as notas.'}</span>
                                </PettIf>
                            </div>
                            <PettGrid className="mt-2" listagem={cte.NOTAS ?? []} rowSelect={(row) => visualizando && setNotaModal({ nota: row })}>
                                <PettColumn field="CTN_TIPONOTA" header="Tipo"></PettColumn>
                                <PettColumn field="CTN_NUMERO" header="Número" align="right" alignHeader="right"></PettColumn>
                                <PettColumn field="CTN_SERIE" header="Série" align="center" alignHeader="center"></PettColumn>
                                <PettColumn field="CTN_CHAVEACESSO" header="Chave de acesso"></PettColumn>
                                <PettColumn field="CTN_DTEMISSAO" header="Emissão" body={(row) => formatarDataStr2(row, 'CTN_DTEMISSAO')}></PettColumn>
                                <PettColumn field="CTN_VALORTOTAL" header="Valor" body={(row) => formatarMoeda(row, 'CTN_VALORTOTAL')} align="right" alignHeader="right"></PettColumn>
                                <PettColumn field="CTN_PESO" header="Peso" align="right" alignHeader="right"></PettColumn>
                            </PettGrid>
                            <div className="text-end mt-1 me-2">
                                Valor das notas <strong>{formatarMoedaStr(cte.CTE_VALORNOTAS)}</strong> · peso total <strong>{Number(cte.CTE_PESOTOTAL ?? 0).toLocaleString('pt-BR', { maximumFractionDigits: 4 })}</strong>
                            </div>
                        </PettTabPanel>

                        <PettTabPanel header="Carga">
                            <div className="row g-1 mb-1">
                                <PettFieldText size="col-lg-6 col-md-6 col-sm-12" label="PRODUTO PREDOMINANTE" name="CTE_PRODUTOPREDOM" value={cte.CTE_PRODUTOPREDOM} set={setCte} length={60} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldText size="col-lg-6 col-md-6 col-sm-12" label="OUTRAS CARACTERÍSTICAS DA CARGA" name="CTE_CARGAOUTRASCARAC" value={cte.CTE_CARGAOUTRASCARAC} set={setCte} length={30} readOnly={disableFields} disabled={disableFields}/>
                            </div>
                            <strong>Informações de quantidade da carga</strong>
                            <PettIf condicional={editavel}>
                                <div className="row g-1 mb-1 pt-1 align-items-end">
                                    <PettFieldDrop size="col-lg-2 col-md-3 col-sm-6" label="UNIDADE" name="CCG_UNIDADEMEDIDA" value={carga.CCG_UNIDADEMEDIDA} set={setCarga} options={selectUnidadeMedidaCte}/>
                                    <PettFieldText size="col-lg-3 col-md-4 col-sm-6" label="TIPO DA MEDIDA (EX.: PESO BRUTO)" name="CCG_TIPOMEDIDA" value={carga.CCG_TIPOMEDIDA} set={setCarga} length={20} upper/>
                                    <PettFieldFloat size="col-lg-2 col-md-3 col-sm-6" label="QUANTIDADE" name="CCG_QUANTIDADE" value={carga.CCG_QUANTIDADE} set={setCarga}/>
                                    <div className="col-auto d-flex gap-1">
                                        <PettButton caption="Incluir" icone="plus" click={incluirCarga}/>
                                        <PettButton caption="Excluir Todas" icone="trash_can" condicional={(cte.CARGA ?? []).length > 0}
                                            click={() => operacaoItens('cargasexcluir', {}, 'Eliminar todas as informações de carga deste CT-e?')}/>
                                    </div>
                                </div>
                            </PettIf>
                            <PettGrid className="mt-2" listagem={cte.CARGA ?? []}
                                rowSelect={(row) => editavel && operacaoItens('cargaexcluir', { CCG_CODIGO: row.CCG_CODIGO }, 'Eliminar a informação de carga ' + row.CCG_TIPOMEDIDA + '?')}>
                                <PettColumn field="CCG_UNIDADEMEDIDA" header="Unidade"></PettColumn>
                                <PettColumn field="CCG_TIPOMEDIDA" header="Tipo da medida"></PettColumn>
                                <PettColumn field="CCG_QUANTIDADE" header="Quantidade" align="right" alignHeader="right"></PettColumn>
                            </PettGrid>
                            <PettIf condicional={editavel && (cte.CARGA ?? []).length > 0}>
                                <div className="small mt-1">Clique na linha para eliminar.</div>
                            </PettIf>
                        </PettTabPanel>

                        <PettTabPanel header="Valores">
                            <div className="row g-1 mb-1">
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="VALOR FRETE" name="CTE_VALORFRETE" value={cte.CTE_VALORFRETE} set={setCte} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="VALOR SEGURO" name="CTE_VALORSEGURO" value={cte.CTE_VALORSEGURO} set={setCte} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="OUTROS VALORES" name="CTE_VALOROUTROS" value={cte.CTE_VALOROUTROS} set={setCte} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldFloat size="col-lg-2 col-md-4 col-sm-6" label="DESCONTO %" name="CTE_DESCPORC" value={cte.CTE_DESCPORC} set={setCte} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="DESCONTO R$" name="CTE_DESCVALOR" value={cte.CTE_DESCVALOR} set={setCte} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="VALOR TOTAL" name="CTE_VALORTOTAL" value={cte.CTE_VALORTOTAL} readOnly disabled/>
                            </div>
                            <div className="small mb-2">Com o desconto em %, o desconto em R$ é recalculado ao salvar.</div>
                            <strong>ICMS</strong>
                            <div className="row g-1 mb-1 pt-1">
                                <PettFieldLoc size="col-lg-2 col-md-3 col-sm-4" label="CST ICMS" name="CTE_CSTICMS" value={cte.CTE_CSTICMS} set={setCte} keyfilter="int" onClick={() => setShowLoc('icms')} onBlur={(e) => localizar(ICMS, e.target.value, setCte, mapaIcms)} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldText size="col-lg-4 col-md-9 col-sm-8" label="DESCRIÇÃO CST" name="ICM_DESCRICAO" value={cte.ICM_DESCRICAO} readOnly disabled/>
                                <PettFieldFloat size="col-lg-2 col-md-4 col-sm-6" label="ALÍQUOTA ICMS" name="CTE_ALIQICMS" value={cte.CTE_ALIQICMS} set={setCte} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldFloat size="col-lg-2 col-md-4 col-sm-6" label="REDUÇÃO BASE %" name="CTE_ALIQICMSRED" value={cte.CTE_ALIQICMSRED} set={setCte} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="BASE ICMS" name="CTE_BASEICMS" value={cte.CTE_BASEICMS} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="TOTAL ICMS" name="CTE_TOTALICMS" value={cte.CTE_TOTALICMS} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="BASE ICMS REDUZIDA" name="CTE_BASEICMSRED" value={cte.CTE_BASEICMSRED} set={setCte} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="BASE ICMS ST" name="CTE_BASEICMSST" value={cte.CTE_BASEICMSST} set={setCte} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldFloat size="col-lg-2 col-md-4 col-sm-6" label="ALÍQUOTA ICMS ST" name="CTE_ALIQICMSST" value={cte.CTE_ALIQICMSST} set={setCte} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="TOTAL ICMS ST" name="CTE_TOTALICMSST" value={cte.CTE_TOTALICMSST} set={setCte} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="CRÉDITO ICMS" name="CTE_VALORCREDITOICMS" value={cte.CTE_VALORCREDITOICMS} set={setCte} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldFloat size="col-lg-2 col-md-4 col-sm-6" label="ALÍQ. ICMS UF REMETENTE" name="CTE_ICMSALIQUOTAUF" value={cte.CTE_ICMSALIQUOTAUF} readOnly disabled/>
                            </div>
                            <strong>Partilha do ICMS (DIFAL) e FCP</strong>
                            <div className="row g-1 mb-1 pt-1">
                                <PettFieldFloat size="col-lg-2 col-md-4 col-sm-6" label="ALÍQ. INTERESTADUAL" name="CTE_ALIQICMSINTER" value={cte.CTE_ALIQICMSINTER} set={setCte} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldFloat size="col-lg-2 col-md-4 col-sm-6" label="PARTILHA UF FIM %" name="CTE_ALIQICMSINTERPART" value={cte.CTE_ALIQICMSINTERPART} set={setCte} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldFloat size="col-lg-2 col-md-4 col-sm-6" label="ALÍQ. ICMS UF FIM" name="CTE_ALIQICMSUFFIM" value={cte.CTE_ALIQICMSUFFIM} set={setCte} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="ICMS UF INÍCIO" name="CTE_TOTALICMSUFINI" value={cte.CTE_TOTALICMSUFINI} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="ICMS UF FIM" name="CTE_TOTALICMSUFFIM" value={cte.CTE_TOTALICMSUFFIM} readOnly disabled/>
                                <PettFieldFloat size="col-lg-1 col-md-2 col-sm-3" label="FCP %" name="CTE_ALIQFCP" value={cte.CTE_ALIQFCP} set={setCte} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldMoney size="col-lg-1 col-md-2 col-sm-3" label="FCP" name="CTE_TOTALFCP" value={cte.CTE_TOTALFCP} readOnly disabled/>
                                <PettFieldFloat size="col-lg-2 col-md-4 col-sm-6" label="TRIBUTOS APROX. %" name="CTE_ALIQTRIBUTOS" value={cte.CTE_ALIQTRIBUTOS} set={setCte} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="TRIBUTOS APROX." name="CTE_TOTALTRIBUTOS" value={cte.CTE_TOTALTRIBUTOS} readOnly disabled/>
                            </div>
                            <strong>Pagamento</strong>
                            <div className="row g-1 mb-1 pt-1">
                                <PettFieldLoc size="col-lg-2 col-md-3 col-sm-4" label="CONDIÇÃO" name="CTE_CONDICAO" value={cte.CTE_CONDICAO} set={setCte} keyfilter="int" onClick={() => setShowLoc('condicao')} onBlur={(e) => localizar(CONDICOES, e.target.value, setCte, mapaCondicoes)} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldText size="col-lg-4 col-md-9 col-sm-8" label="DESCRIÇÃO CONDIÇÃO" name="CPG_DESCRICAO" value={cte.CPG_DESCRICAO} readOnly disabled/>
                                <PettFieldDrop size="col-lg-2 col-md-4 col-sm-6" label="FORMA PAGAMENTO" name="CTE_FORMAPAGTO" value={cte.CTE_FORMAPAGTO} set={setCte} options={selectFormaPagamento} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldText size="col-lg-2 col-md-4 col-sm-6" label="DIA VENCIMENTO (0 A 28)" name="CTE_DIAPREFERENCIAL" value={cte.CTE_DIAPREFERENCIAL} set={setCte} keyfilter="int" length={2} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldMoney size="col-lg-2 col-md-4 col-sm-6" label="TOTAL COMISSÃO" name="CTE_TOTALCOMISSAO" value={cte.CTE_TOTALCOMISSAO} readOnly disabled/>
                            </div>
                            <PettIf condicional={!!cte.CTE_CONDICAOMEMO}>
                                <div className="font-monospace small mt-2" style={{ whiteSpace: 'pre' }}>{cte.CTE_CONDICAOMEMO}</div>
                            </PettIf>
                        </PettTabPanel>

                        <PettTabPanel header="Rodoviário">
                            <div className="row g-1 mb-1">
                                <PettFieldDrop size="col-lg-2 col-md-3 col-sm-6" label="LOTAÇÃO" name="CTE_LOTACAO" value={cte.CTE_LOTACAO} set={setCte} options={selectLotacao} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="CIOT" name="CTE_CIOT" value={cte.CTE_CIOT} set={setCte} keyfilter="int" length={12} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldText size="col-lg-5 col-md-6 col-sm-12" label="MOTORISTA" name="CTE_MOTORISTA" value={cte.CTE_MOTORISTA} set={setCte} length={60} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldMask size="col-lg-3 col-md-6 col-sm-12" label="CPF MOTORISTA" name="CTE_MOTORISTACPF" value={cte.CTE_MOTORISTACPF} set={setCte} mask="999.999.999-99" readOnly={disableFields} disabled={disableFields}/>
                            </div>
                            <strong>Veículos</strong>
                            <PettIf condicional={editavel}>
                                <div className="d-flex flex-wrap gap-1 pt-1">
                                    <PettButton caption="Incluir Veículo" icone="plus" click={() => setShowLoc('frota')}/>
                                    <PettButton caption="Excluir Todos" icone="trash_can" condicional={(cte.VEICULOS ?? []).length > 0}
                                        click={() => operacaoItens('veiculosexcluir', {}, 'Eliminar todos os veículos deste CT-e?')}/>
                                </div>
                            </PettIf>
                            <PettGrid className="mt-2" listagem={cte.VEICULOS ?? []}
                                rowSelect={(row) => editavel && operacaoItens('veiculoexcluir', { CTV_CODIGO: row.CTV_CODIGO }, 'Eliminar o veículo ' + row.CTV_PLACA + ' do CT-e?')}>
                                <PettColumn field="CTV_VEICULO" header="Frota"></PettColumn>
                                <PettColumn field="CTV_PLACA" header="Placa"></PettColumn>
                                <PettColumn field="CTV_RENAVAM" header="Renavam"></PettColumn>
                                <PettColumn field="CTV_TIPOVEICULO" header="Tipo"></PettColumn>
                                <PettColumn field="CTV_TIPOPROPRIEDADE" header="Propriedade"></PettColumn>
                                <PettColumn field="CTV_ESTADO" header="UF" align="center" alignHeader="center"></PettColumn>
                            </PettGrid>
                            <PettIf condicional={editavel && (cte.VEICULOS ?? []).length > 0}>
                                <div className="small mt-1">Clique na linha para eliminar.</div>
                            </PettIf>
                        </PettTabPanel>

                        <PettTabPanel header="Aéreo">
                            <PettIf condicional={modal!=='02'}>
                                <div className="small mb-2">Estes campos só são usados no modal 02 - AEREO.</div>
                            </PettIf>
                            <div className="row g-1 mb-1">
                                <PettFieldText size="col-lg-2 col-md-4 col-sm-6" label="MINUTA" name="CTE_AEREOMINUTA" value={cte.CTE_AEREOMINUTA} set={setCte} keyfilter="int" length={9} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldText size="col-lg-2 col-md-4 col-sm-6" label="N. OPER. CONHEC. AÉREO" name="CTE_AEREOOCA" value={cte.CTE_AEREOOCA} set={setCte} length={11} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldDate size="col-lg-2 col-md-4 col-sm-6" label="DATA PREVISTA" name="CTE_AEREODTPREVISTA" value={cte.CTE_AEREODTPREVISTA} set={setCte} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldText size="col-lg-4 col-md-6 col-sm-12" label="FILIAL EMISSORA" name="CTE_AEREONOMEFILIAL" value={cte.CTE_AEREONOMEFILIAL} set={setCte} length={20} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldText size="col-lg-2 col-md-6 col-sm-6" label="IATA" name="CTE_AEREOIATA" value={cte.CTE_AEREOIATA} set={setCte} length={14} readOnly={disableFields} disabled={disableFields}/>
                            </div>
                            <div className="row g-1 mb-1">
                                <PettFieldDrop size="col-lg-3 col-md-6 col-sm-12" label="CLASSE TARIFA" name="CTE_AEREOTARIFACLASSE" value={cte.CTE_AEREOTARIFACLASSE} set={setCte} options={selectAereoTarifaClasse} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="CÓDIGO TARIFA" name="CTE_AEREOTARIFACODIGO" value={cte.CTE_AEREOTARIFACODIGO} set={setCte} keyfilter="int" length={4} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldMoney size="col-lg-2 col-md-3 col-sm-6" label="VALOR TARIFA" name="CTE_AEREOTARIFAVALOR" value={cte.CTE_AEREOTARIFAVALOR} set={setCte} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldText size="col-lg-3 col-md-6 col-sm-6" label="DIMENSÃO (0000X0000X0000)" name="CTE_AEREODIMENSAO" value={cte.CTE_AEREODIMENSAO} set={setCte} length={14} upper readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldText size="col-lg-2 col-md-6 col-sm-6" label="MANUSEIO" name="CTE_AEREOIMP" value={cte.CTE_AEREOIMP} set={setCte} length={3} upper readOnly={disableFields} disabled={disableFields}/>
                            </div>
                        </PettTabPanel>

                        <PettTabPanel header="Outros">
                            <div className="row g-1 mb-1">
                                <PettFieldText size="col-lg-6 col-md-12" label="CHAVE DO CT-E REFERENCIADO (COMPLEMENTO/ANULAÇÃO/SUBSTITUTO)" name="CTE_CTEREFERENCIADO" value={cte.CTE_CTEREFERENCIADO} set={setCte} length={44} keyfilter="int" readOnly={disableFields} disabled={disableFields}/>
                            </div>
                            <div className="row g-1 mb-1">
                                <PettFieldTextArea size="col-12" label="OBSERVAÇÕES" name="CTE_OBSERVACOES" value={cte.CTE_OBSERVACOES} set={setCte} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldTextArea size="col-12" label="INFORMAÇÕES ADICIONAIS FISCO" name="CTE_INFOADICFISCO" value={cte.CTE_INFOADICFISCO} set={setCte} readOnly={disableFields} disabled={disableFields}/>
                            </div>
                            <strong>Recebimento</strong>
                            <div className="row g-1 mb-1 pt-1">
                                <PettFieldText size="col-lg-2 col-md-4 col-sm-6" label="DATA RECEBIMENTO" name="CTE_RECEBIDODATA" value={formatarDataStr(cte.CTE_RECEBIDODATA)} readOnly disabled/>
                                <PettFieldText size="col-lg-4 col-md-8 col-sm-6" label="RECEBIDO POR" name="CTE_RECEBIDOPOR" value={cte.CTE_RECEBIDOPOR} readOnly disabled/>
                                <PettFieldText size="col-lg-2 col-md-4 col-sm-6" label="DATA CADASTRO" name="CTE_DTCADASTRO" value={formatarDataStr(cte.CTE_DTCADASTRO)} readOnly disabled/>
                                <PettFieldText size="col-lg-2 col-md-4 col-sm-6" label="DATA BAIXA" name="CTE_BAIXADATA" value={formatarDataStr(cte.CTE_BAIXADATA)} readOnly disabled/>
                                <PettFieldText size="col-lg-2 col-md-4 col-sm-6" label="BAIXADO POR" name="CTE_BAIXAPOR" value={cte.CTE_BAIXAPOR} readOnly disabled/>
                            </div>
                            <strong>Autorização</strong>
                            <div className="row g-1 mb-1 pt-1">
                                <PettFieldText size="col-lg-3 col-md-6 col-sm-6" label="PROTOCOLO AUTORIZAÇÃO" name="CTE_PROTOCOLO" value={cte.CTE_PROTOCOLO} readOnly disabled/>
                                <PettFieldText size="col-lg-3 col-md-6 col-sm-6" label="DATA HORA AUTORIZAÇÃO" name="CTE_PROTOCOLODH" value={cte.CTE_PROTOCOLODH} readOnly disabled/>
                                <PettFieldText size="col-lg-3 col-md-6 col-sm-6" label="RECIBO DE ENVIO" name="CTE_RECIBO" value={cte.CTE_RECIBO} readOnly disabled/>
                                <PettFieldText size="col-lg-3 col-md-6 col-sm-6" label="DATA HORA RECIBO" name="CTE_RECIBODH" value={cte.CTE_RECIBODH} readOnly disabled/>
                            </div>
                            <strong>Cancelamento</strong>
                            <div className="row g-1 mb-1 pt-1">
                                <PettFieldText size="col-lg-6 col-md-12" label="MOTIVO CANCELAMENTO" name="CTE_MOTIVOCANCELAMENTO" value={cte.CTE_MOTIVOCANCELAMENTO} readOnly disabled/>
                                <PettFieldText size="col-lg-3 col-md-6 col-sm-6" label="PROTOCOLO CANCELAMENTO" name="CTE_PROTOCOLOCANC" value={cte.CTE_PROTOCOLOCANC} readOnly disabled/>
                                <PettFieldText size="col-lg-3 col-md-6 col-sm-6" label="DATA HORA CANCELAMENTO" name="CTE_PROTOCOLOCANCDH" value={cte.CTE_PROTOCOLOCANCDH} readOnly disabled/>
                            </div>
                            <strong>Inutilização</strong>
                            <div className="row g-1 mb-1 pt-1">
                                <PettFieldText size="col-lg-6 col-md-12" label="MOTIVO INUTILIZAÇÃO" name="CTE_MOTIVOINUTILIZACAO" value={cte.CTE_MOTIVOINUTILIZACAO} readOnly disabled/>
                                <PettFieldText size="col-lg-3 col-md-6 col-sm-6" label="PROTOCOLO INUTILIZAÇÃO" name="CTE_PROTOCOLOINUT" value={cte.CTE_PROTOCOLOINUT} readOnly disabled/>
                                <PettFieldText size="col-lg-3 col-md-6 col-sm-6" label="DATA HORA INUTILIZAÇÃO" name="CTE_PROTOCOLOINUTDH" value={cte.CTE_PROTOCOLOINUTDH} readOnly disabled/>
                            </div>
                        </PettTabPanel>
                    </PettTab>
                </PettIf>
            </ColunaCentral>
            <div className="mb-5"></div>
        </PettIf>

        <PettIf condicional={operacao==="listar" || operacao===""}>
            <ColunaCentral left="false" right="false" className="container-fluid pt-3">
                <div className="row mb-2 g-1">
                    <PettFieldText size="col-xl-1 col-lg-2 col-md-3 col-sm-4" label="NÚMERO" name="CTE_CODIGO" value={pesquisa.CTE_CODIGO} set={setPesquisa} keyfilter="int"/>
                    <PettFieldDate size="col-xl-1 col-lg-2 col-md-3 col-sm-4" label="DATA INICIAL" name="datainicial" value={pesquisa.datainicial} set={setPesquisa}/>
                    <PettFieldDate size="col-xl-1 col-lg-2 col-md-3 col-sm-4" label="DATA FINAL" name="datafinal" value={pesquisa.datafinal} set={setPesquisa}/>
                    <PettFieldDrop size="col-xl-2 col-lg-2 col-md-3 col-sm-4" label="STATUS" name="CTE_STATUS" value={pesquisa.CTE_STATUS} options={selectStatusVendas} set={setPesquisa}/>
                    <PettFieldText size="col-xl-2 col-lg-4 col-md-6 col-sm-8" label="REMETENTE" name="CTE_REMNOME" value={pesquisa.CTE_REMNOME} set={setPesquisa}/>
                    <PettFieldText size="col-xl-2 col-lg-4 col-md-6 col-sm-8" label="DESTINATÁRIO" name="CTE_DESNOME" value={pesquisa.CTE_DESNOME} set={setPesquisa}/>
                    <PettFieldText size="col-xl-1 col-lg-2 col-md-3 col-sm-4" label="REFERÊNCIA" name="CTE_REFERENCIA" value={pesquisa.CTE_REFERENCIA} set={setPesquisa}/>
                    <PettFieldText size="col-xl-2 col-lg-6 col-md-9 col-sm-12" label="CHAVE DE ACESSO" name="CTE_CHAVEACESSO" value={pesquisa.CTE_CHAVEACESSO} set={setPesquisa} keyfilter="int"/>
                </div>

                <div className="box shadow-sm">
                    <PettButton caption="Pesquisar" icone="search" click={pesquisar}/>
                    <PettButton caption="Limpar" icone="reset" click={reset}/>
                </div>

                <PettGrid className="mt-4" listagem={listagem} rowSelect={(row) => visualizar(row.CTE_CODIGO)}>
                    <PettColumn field="CTE_CODIGO" header="Número" sortable></PettColumn>
                    <PettColumn field="CTE_DTEMISSAO" header="Emissão" body={(row) => formatarDataStr2(row, 'CTE_DTEMISSAO')} sortable></PettColumn>
                    <PettColumn field="CTE_STATUS" header="Status" body={(row) => badgeStatus(row.CTE_STATUS)} align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="CTE_REMNOME" header="Remetente" sortable></PettColumn>
                    <PettColumn field="CTE_DESNOME" header="Destinatário" sortable></PettColumn>
                    <PettColumn field="CTE_MODAL" header="Modal"></PettColumn>
                    <PettColumn field="CTE_VALORTOTAL" header="Valor Total" body={(row) => formatarMoeda(row, 'CTE_VALORTOTAL')} align="right" alignHeader="right"></PettColumn>
                    <PettColumn field="VEN_NOME" header="Vendedor"></PettColumn>
                    <PettColumn field="CTE_REFERENCIA" header="Referência"></PettColumn>
                </PettGrid>
                <Sentinela onIntersect={() => carregarMais(operacao, pesquisa)} carregando={carregandoLista} final={final} length={listagem.length} erro={erro}/>
            </ColunaCentral>
        </PettIf>

        <Rodape />
        <ClientesLoc showModal={showLoc==='remetente'}    onCloseModal={(data) => fecharLoc(data, mapaRemetentes)}/>
        <ClientesLoc showModal={showLoc==='destinatario'} onCloseModal={(data) => fecharLoc(data, mapaDestinatarios)}/>
        <ClientesLoc showModal={showLoc==='expedidor'}    onCloseModal={(data) => fecharLoc(data, mapaExpedidores)}/>
        <ClientesLoc showModal={showLoc==='recebedor'}    onCloseModal={(data) => fecharLoc(data, mapaRecebedores)}/>
        <ClientesLoc showModal={showLoc==='tomador'}      onCloseModal={(data) => fecharLoc(data, mapaTomadores)}/>
        <NaturezasLoc showModal={showLoc==='cfop'}        onCloseModal={(data) => fecharLoc(data, mapaNaturezas)}/>
        <VendedoresLoc showModal={showLoc==='vendedor'}   onCloseModal={(data) => fecharLoc(data, mapaVendedores)}/>
        <CondicoesLoc showModal={showLoc==='condicao'}    onCloseModal={(data) => fecharLoc(data, mapaCondicoes)}/>
        <IcmsLoc showModal={showLoc==='icms'}             onCloseModal={(data) => fecharLoc(data, mapaIcms)}/>
        <FrotasLoc showModal={showLoc==='frota'}          onCloseModal={veiculoSelecionado}/>

        <CtesNotas showModal={!!notaModal} cte={cte} nota={notaModal?.nota ?? null} editavel={editavel}
            onCloseModal={(dados) => { setNotaModal(null); if (dados) setCte(dados); }}/>
        <PettIf condicional={showRelatorios}>
            <CtesRel showModal={showRelatorios} onCloseModal={() => setShowRelatorios(false)}/>
        </PettIf>
        <PettIf condicional={showArquivos}>
            <NfesArquivos showModal={showArquivos} onCloseModal={() => setShowArquivos(false)} endpoint={ENDPOINT}
                chave={{ CTE_CODIGO: cte.CTE_CODIGO }} documento={'do CT-e ' + cte.CTE_CODIGO} podeZip={cte.CTE_STATUS!=='A'}/>
        </PettIf>
        <PettIf condicional={showReceber}>
            <NfesMovimentos showModal={showReceber} onCloseModal={() => setShowReceber(false)} tipo="receber" endpoint={ENDPOINT}
                chave={{ CTE_CODIGO: cte.CTE_CODIGO }} documento={'do CT-e ' + cte.CTE_CODIGO}/>
        </PettIf>
        <PettIf condicional={showZipar}>
            <ZiparDFE showModal={showZipar} onCloseModal={() => setShowZipar(false)} endpoint={ENDPOINT} tipo="CTE"/>
        </PettIf>
        <PettIf condicional={!!envioEmail}>
            <EmailsEnviar showModal={!!envioEmail} inicial={envioEmail?.inicial} anexosFixos={envioEmail?.anexos ?? []}
                onCloseModal={() => setEnvioEmail(null)}/>
        </PettIf>

        <PettModal show={!!retornoSefaz} title={retornoSefaz?.titulo ?? ''} fechar={false} size="lg">
            <div className="font-monospace small" style={{ whiteSpace: 'pre-wrap', maxHeight: '60vh', overflow: 'auto' }}>{retornoSefaz?.texto}</div>
            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-end">
                    <PettButton caption="Fechar" icone="cancel" click={() => setRetornoSefaz(null)}/>
                </div>
            </PettModal.Footer>
        </PettModal>

        <PettModal show={!!justificativa} title={(justificativa?.op==='inutilizar' ? 'Inutilizar o CT-e ' : 'Cancelar o CT-e ') + cte.CTE_CODIGO} fechar={false} size="md">
            <div className="row g-1">
                <PettFieldTextArea size="col-12" label="JUSTIFICATIVA (MÍNIMO 15 CARACTERES)" name="TEXTO" value={justificativa?.TEXTO ?? ''} set={setJustificativa} rows={3} maxLength={255}/>
            </div>
            <div className="small mt-2">
                {justificativa?.op==='inutilizar'
                    ? 'O número do CT-e será inutilizado na SEFAZ. Depois disso, o conhecimento não pode mais ser emitido nem alterado.'
                    : 'O cancelamento é registrado na SEFAZ e, em seguida, as contas a receber em aberto são canceladas. As contas já baixadas aparecem no resultado, para o estorno manual.'}
            </div>
            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-end gap-1">
                    <PettButton caption={justificativa?.op==='inutilizar' ? 'Inutilizar' : 'Cancelar CT-e'} icone="checkmark" click={confirmarJustificativa}/>
                    <PettButton caption="Voltar" icone="cancel" click={() => setJustificativa(null)}/>
                </div>
            </PettModal.Footer>
        </PettModal>

        <PettModal show={!!recebido} title={'Dados de recebimento do CT-e ' + cte.CTE_CODIGO} fechar={false} size="md">
            <div className="row g-1">
                <PettFieldDate size="col-5" label="DATA" name="CTE_RECEBIDODATA" value={recebido?.CTE_RECEBIDODATA ?? ''} set={setRecebido}/>
                <PettFieldText size="col-7" label="RECEBIDO POR" name="CTE_RECEBIDOPOR" value={recebido?.CTE_RECEBIDOPOR ?? ''} set={setRecebido} length={40}/>
            </div>
            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-end gap-1">
                    <PettButton caption="Gravar" icone="checkmark" click={gravarRecebido}/>
                    <PettButton caption="Cancelar" icone="cancel" click={() => setRecebido(null)}/>
                </div>
            </PettModal.Footer>
        </PettModal>
    </>
}

export default Ctes;
