//Atualizacoes:
//2026.11.23 - Representante (NFE_REPRESENTANTE) e aba Reforma Tributaria (IBS/CBS/IS, ente governamental e nota de debito/credito); envia o representante ao salvar; imports reorganizados.
//2026.12.03 - Botao Funcoes: Recriar chave de acesso (op recriarchave, nota em aberto e sem protocolo) e Consultar status do servico
//             (op status, com os parametros e o certificado da empresa).
//2026.12.03 - Botao Imprimir (DANFE e Baixar PDF do DANFE, op danfe), Relatorios (NfesRel, rel01..rel08) e, no Funcoes, Arquivos XML
//             da NF-e (NfesArquivos), Baixar ZIP dos XMLs (op zip) e Zipar os XMLs do mes (NfesZipar).
//2026.12.03 - Emissao na SEFAZ (Funcoes): Enviar NF-e (op enviar), Consultar NF-e (consultar), Informar protocolo (protocolo) e
//             Recriar XML procNFe (recriarprocnfe); o retorno da SEFAZ aparece numa janela.
//2026.12.03 - Campos do FormNfe que faltavam: destinatario (so leitura, copiado do cliente pelo Phill ao salvar), data de emissao,
//             finalidade, tipo de emissao, intermediador, dados da transportadora, IRRF, custo/lucro, aba Exportacao e, em Outros,
//             venda, tabela de preco e cartas de correcao. Corrigidos os nomes NFE_DTBAIXA, NFE_CONFERIDOEM e NFE_VALORDESPACESS (nao
//             existem: NFE_BAIXADATA, NFE_CONFERIDODATA e NFE_VALORDESPACES) e a coluna Venda da grade dos itens.
//2026.12.03 - Funcoes: Finalizar NF-e (op finalizar: pedido de venda, estoque, contas a receber e pontos), com o log do processo.
//2026.12.04 - Editar, Inserir Item e Recriar chave so com a NF-e em aberto e sem protocolo de autorizacao (nfeAberta); antes a nota
//             autorizada podia ser editada.
//2026.12.04 - Rota /nfes/:id abre direto a NF-e (usada pelo Gerar/Abrir NFe de Vendas).
//2026.12.04 - Funcoes: Alterar campo movimentacao estoque/financeiro (nota em aberto) e Alterar calculos para manual/automatico (em
//             aberto e sem protocolo), ops movestoque, movfinanceiro e manual, como no FormNfe do Firenet.
//2026.12.04 - Funcoes: Localizar a NF-e no contas a receber e na movimentacao do estoque (NfesMovimentos, ops receber e estoque).
//2026.12.07 - Funcoes: Cancelar NF-e (op cancelar, com justificativa: SEFAZ e estorno do estoque/financeiro), Cancelar NF-e denegada
//             (cancelardenegada), Inutilizar NF-e (inutilizar, agora na SEFAZ), Inutilizacao de faixa de NF-e (/nfesinutilizadas) e
//             Cartas de correcao (NfesCCe), como no FormNfe do Firenet.
//2026.12.07 - Botao Enviar: NF-e por e-mail (op email: EmailsEnviar com o XML, o DANFE e os boletos anexados) e por WhatsApp (op
//             whatsapp + WhatsAppEnviar com a op enviarnfe), como o EnviarNFePorEmail1Click/EnviarNFePorWhatsApp1Click do FormNfe.
//2026.12.07 - Menu Funcoes dividido: botoes Transmitir (enviar para a SEFAZ) e Finalizar, e os menus SEFAZ (consultar, protocolo,
//             cancelar, inutilizar, cartas de correcao), XML (arquivos da nota), Funcoes (ajustes e localizar) e Utilitarios (o que nao
//             depende da nota: inutilizacao de faixa, zipar XMLs do mes e status do servico; aparece tambem na listagem).
//2026.12.07 - Nova NF-e: finalidade '1 - NFE NORMAL' e tipo de emissao do PAR_NFETIPOEMISSAO (op parametros), como no AfterInsert do Firenet.
//2026.12.07 - Botao Atualizar Itens (NF-e em aberto e sem protocolo): AtualizarItens com a op atualizaritens (FormNfeAlterarProdutos).
//2026.12.07 - Zipar arquivos XML pelo componente ZiparDFE (NF-e, NFC-e, NFS-e, CT-e e MDF-e, como o FormZiparDFE), no lugar do NfesZipar.
//2026.12.09 - Aba Notas Referenciadas (aba do FormNfe do Firenet): grade com o tipo, o resumo e a chave; Incluir, Excluir Todas e clique
//             na linha abrem o NfesReferenciadas (ops referenciada* de firenet/nfes; a lista vem no visualizar, REFERENCIADAS). Aviso
//             quando a finalidade exige referencia (complementar e devolucao).
//2026.12.09 - Grade dos itens: coluna DI (quantidade de adicoes, ADICOES do visualizar) que abre o item direto na aba Importacao, e
//             aviso dos itens com DI sem adicao (no Firenet as adicoes ficavam no botao direito da grade).
//2026.12.09 - Avisos no PettAlert do pacote (antes div com as classes alert do Bootstrap).
//2026.12.09 - Funcoes: Gerar boletos (NfesGerarBoletos, NF-e finalizada). Itens: menu com Reordenar e Excluir todos (ops reordenaritens e
//             excluiritens, como o menu Itens do FormNfe) e a quantidade total ao lado (o Total Quantidade do Firenet).
//2026.12.09 - Reordenar e Excluir Todos em dois botoes, no lugar do menu Itens.
//2026.12.10 - Aviso de ambiente de homologacao (PAR_TIPOAMBIENTE da op parametros, buscada ao abrir a tela; 1 = producao, 2 = homologacao).
//2026.12.15 - Imprimir: etiqueta para embalagem do pedido da nota na impressora de etiquetas (op etiquetapplb), pelo Rocker.
//2026.12.17 - Badges do Bootstrap (span com className="badge") trocados pelo PettBadge.
//2026.12.17 - Abre com a ultima pesquisa do usuario e grava a pesquisa ao pesquisar e ao limpar (usePesquisaSalva, tabela SQLS); o Limpar
//             volta o periodo do mes atual sem recarregar a pagina.
import React, { useContext, useEffect, useRef, useState } from 'react';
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
import { usePesquisaSalva } from '../../Hooks/usePesquisaSalva';
import { useLocalizar, CLIENTES, CONDICOES, FORNECEDORES, NATUREZAS, VENDEDORES  } from '../../Hooks/useLocalizar';
import AtualizadoPor from '../../Componentes/AtualizadoPor.jsx';
import AtualizarItens from './AtualizarItens';
import BarraOpcoes from '../../Componentes/BarraOpcoes';
import BarraSuperior from '../../Componentes/BarraSuperior';
import ClientesLoc from '../../Componentes/Localizadores/ClientesLoc';
import CondicoesLoc from '../../Componentes/Localizadores/CondicoesLoc';
import ColunaCentral from '../../Componentes/ColunaCentral';
import FornecedoresLoc from '../../Componentes/Localizadores/FornecedoresLoc';
import Loading from '../../Componentes/Loading';
import NaturezasLoc from '../../Componentes/Localizadores/NaturezasLoc';
import Rodape from '../../Componentes/Rodape';
import Sentinela from '../../Componentes/Sentinela';
import NfesArquivos from './NfesArquivos';
import NfesCCe from './NfesCCe';
import NfesGerarBoletos from './NfesGerarBoletos';
import NfesItens, { ABA_IMPORTACAO } from './NfesItens';
import NfesMovimentos from './NfesMovimentos';
import NfesReferenciadas, { formatarChave, resumoReferenciada, tiposReferenciada } from './NfesReferenciadas';
import NfesRel from './NfesRel';
import EmailsEnviar from './EmailsEnviar';
import VendedoresLoc from '../../Componentes/Localizadores/VendedoresLoc';
import WhatsAppEnviar from '../../Componentes/WhatsAppEnviar';
import ZiparDFE from '../../Componentes/ZiparDFE';
import { imprimirEtiquetasPPLB } from '../../Rocker';
import { selectDiaVencimento, selectFinalidadeNfe, selectFormaPagamento, selectFrete, selectGovernamental, selectGovernamentalOp, selectIntermediador, selectNotaCredito, selectNotaDebito, selectStatusVendas, selectTipoAtendimento, selectTipoConsumidor, selectTipoEmissaoNfe, selectTipoOperacao } from '../../Combox.js';
import { base64ParaBytes, baixarBase64, pdfViewer, primeiroDiaMes, ultimoDiaMes, formatarDataStr, formatarDataStr2, formatarMoeda, tratarCatch, formatarDataFb, hoje, formatarMoedaStr } from '../../Funcoes';

const mapaClientes        = { NFE_CLIENTE: 'CLI_CODIGO', NFE_CONDICAO: 'CLI_CONDICAO', NFE_CONTATO: 'CLI_CONTATO', NFE_FORMAPAGTO: 'CPG_FORMAPAGTO', NFE_NOME: 'CLI_NOME', NFE_TIPOCONSUMIDOR: 'CLI_TIPOCONSUMIDOR', CPG_DESCRICAO: 'CPG_DESCRICAO', CPG_MEIOPAGAMENTO: 'CPG_MEIOPAGAMENTO' };
const mapaCondicoes       = { NFE_CONDICAO: 'CPG_CODIGO', NFE_FORMAPAGTO: 'CPG_FORMAPAGTO', CPG_DESCRICAO: 'CPG_DESCRICAO', CPG_MEIOPAGAMENTO: 'CPG_MEIOPAGAMENTO' };
const mapaExpedidores     = { NFE_EXPEDIDOPOR: 'VEN_CODIGO', VEN_NOME1: 'VEN_NOME' };
const mapaNaturezas       = { NFE_CFOP: 'NAT_CODIGO', NFE_CFOPDESC: 'NAT_DESCRICAO', NFE_ENTRADASAIDA: 'NAT_ENTRADASAIDA', NFE_MOVIMENTAESTOQUE: 'NAT_MOVIMENTAESTOQUE', NFE_MOVIMENTAFINANCEIRO: 'NAT_MOVIMENTAFINANCEIRO' };
const mapaRepresentantes  = { NFE_REPRESENTANTE: 'VEN_CODIGO', VEN_NOME2: 'VEN_NOME' };
const mapaTransportadoras = { NFE_TRANSPORTADORA: 'FOR_CODIGO', NFE_TRANSPNOME: 'FOR_NOME' };
const mapaVendedores      = { NFE_VENDEDOR: 'VEN_CODIGO', VEN_NOME: 'VEN_NOME' };

function Nfes() {
    const { logout, empresaSelecionada } = useContext(AuthContext);
    const { id } = useParams();
    const navigate = useNavigate();
    const { localizar, selecionar } = useLocalizar();
    const [ listagem, setListagem ] = useState([]);
    const [ carregando, setCarregando ] = useState(false);
    const [ pagina, setPagina ] = useState(0);
    const [ final, setFinal ] = useState(false);
    const [ erro, setErro ] = useState(false);
    const [ disableFields, setDisableFields ] = useState(true);
    const pesquisaVazia = {
        datainicial: formatarDataFb(primeiroDiaMes()),
        datafinal: formatarDataFb(ultimoDiaMes()),
        NFE_CLIENTE: '',
        NFE_CODIGO: '',
        NFE_NOME: '',
        NFE_PEDIDOCLIENTE: '',
        NFE_STATUS: 'T',
    };
    const { pesquisa, setPesquisa, carregarPesquisa, gravarPesquisa } = usePesquisaSalva('Nfes', pesquisaVazia);
    const [ nfeOri, setNfeOri ] = useState({});
    const [ nfe, setNfe ] = useState({
        NFE_CLIENTE: '',
        NFE_CODIGO: '',
        NFE_STATUS: 'A',
    });
    const [ nfeItem, setNfeItem ] = useState({
        NFI_CODIGO: '',
    });
    const [ nfeItens, setNfeItens ] = useState([]);
    const [ showRelatorios, setShowRelatorios ] = useState(false);
    const [ showArquivos, setShowArquivos ] = useState(false);
    const [ showZipar, setShowZipar ] = useState(false);
    const [ movimentos, setMovimentos ] = useState(''); // '' | 'receber' | 'estoque' (NfesMovimentos)
    const [ retornoSefaz, setRetornoSefaz ] = useState(null); // { titulo, texto }
    const [ protocolo, setProtocolo ] = useState(null);       // { PROTOCOLO, DATAHORA } com o modal aberto
    const [ justificativa, setJustificativa ] = useState(null); // { op: 'cancelar' | 'inutilizar', TEXTO } com o modal aberto
    const [ showCCe, setShowCCe ] = useState(false);
    const [ showAtualizarItens, setShowAtualizarItens ] = useState(false);
    const [ envioWhatsApp, setEnvioWhatsApp ] = useState(null); // { NFE_CLIENTE, MENSAGEM } do envio por WhatsApp aberto
    const [ envioEmail, setEnvioEmail ] = useState(null);       // { inicial, anexos } do envio por e-mail aberto
    const [ operacao, setOperacao ] = useState('inserir');
    const [ operacaoItem, setOperacaoItem ] = useState('inserir');
    const [ showClientesLoc, setShowClientesLoc ] = useState(false);
    const [ showCondicoesLoc, setShowCondicoesLoc ] = useState(false);
    const [ showExpedidoresLoc, setShowExpedidoresLoc ] = useState(false);
    const [ showNaturezasLoc, setShowNaturezasLoc ] = useState(false);
    const [ showRepresentantesLoc, setShowRepresentantesLoc ] = useState(false);
    const [ showVendedoresLoc, setShowVendedoresLoc ] = useState(false);
    const [ showTransportadorasLoc, setShowTransportadorasLoc ] = useState(false);
    const [ showItem, setShowItem ] = useState(false);
    const [ abaItem, setAbaItem ] = useState(0);                  // aba em que o item abre (ABA_IMPORTACAO pela coluna DI)
    const abrirNaImportacao = useRef(false);                       // clique na coluna DI: o rowSelect da grade vem depois
    const [ referenciadaModal, setReferenciadaModal ] = useState(null); // { linha } com o NfesReferenciadas aberto (linha null = incluir)
    const [ showGerarBoletos, setShowGerarBoletos ] = useState(false);
    const [ homologacao, setHomologacao ] = useState(false); // PAR_TIPOAMBIENTE = 2

    // p: filtros da pesquisa (a ultima pesquisa salva, ao abrir a tela; senao, a da tela).
    async function listar(nPagina,bFinal,bLimpar,p = pesquisa) {
        if (!bFinal) {
            setCarregando(true);    
            const novaPagina=nPagina+1;
                        
            var formData = new FormData();
            formData.set('op', 'listar');
            formData.set('pagina', novaPagina);
            formData.set('empresa', empresaSelecionada.value);
            formData.set('datainicial', formatarDataFb(p.datainicial));
            formData.set('datafinal', formatarDataFb(p.datafinal));
            formData.set('NFE_CLIENTE', p.NFE_CLIENTE);
            formData.set('NFE_NOME', p.NFE_NOME);
            formData.set('NFE_CODIGO', p.NFE_CODIGO);
            formData.set('NFE_PEDIDOCLIENTE', p.NFE_PEDIDOCLIENTE);
            formData.set('NFE_STATUS', p.NFE_STATUS);
            try {
                const response = await Api.post('firenet/nfes',formData);
                if (response.data.erro==='N') {
                    const novaListagem = [];
                    if (response.data.contador > 0) {
                        if (!bLimpar) {
                            novaListagem.push(...listagem); //novalistagem recebe listagem atual.
                            setListagem([]);
                        }
                        novaListagem.push(...response.data.msg); //novalistagem recebe mais a nova listagem.
                    } else {
                        //se ja tem uma listagem, continua com ela
                        //se a pesquisa retornou 30 registros, ao dar scroll para a pagina 2 que retorna com 0 registros, continua com a listagem atual.
                        if (novaPagina > 1) { 
                            novaListagem.push(...listagem); 
                        }
                    }

                    //verifica se pode conter mais registros. 
                    //se retornou com 30 registros, pode ser que ainda tenha mais.
                    //se retornou com menos de 30 registros, é pq chegou no final da lista.
                    if (response.data.contador < response.data.rpp) {
                        setFinal(true);
                    }

                    setListagem(novaListagem);
                    setCarregando(false);
                    setPagina(novaPagina);
                    setErro(false);
                } else {
                    response.data.token==='expirado'?logout():PettMensagem.erro('Ah nãooooo!',response.data.msg);
                }
            } catch (error) {
                tratarCatch('Nfes listar',error,logout);
                setCarregando(false);
                setErro(true);
            }
        }
    }

    // /nfes/:id abre a nota direto (Gerar/Abrir NFe de Vendas).
    useEffect(() => {
        if (Number(id) > 0) visualizar(id);
        else {
            setOperacao('listar');
            setCarregando(true); // mostra o carregando (e segura o Sentinela) enquanto le a ultima pesquisa
            carregarPesquisa().then((p) => listar(0,false,true,p));
        }
    },[id]);

    // ambiente da NF-e (PAR_TIPOAMBIENTE, como o Phill le no envio: o primeiro caractere; 1 = producao, 2 = homologacao).
    useEffect(() => {
        async function lerAmbiente() {
            const formData = new FormData();
            formData.set('op','parametros');
            formData.set('empresa',empresaSelecionada.value);
            try {
                const response = await Api.post('firenet/nfes',formData);
                if (response.data.erro==='S') throw response;
                setHomologacao(String(response.data.msg.PAR_TIPOAMBIENTE ?? '').trim().charAt(0)==='2');
            } catch (error) {
                tratarCatch('Nfes ambiente',error,logout);
            }
        }
        lerAmbiente();
    },[empresaSelecionada.value]);

    function carregarMais() {
        listar(pagina,final,false);
    }

    function registroNulo(valoresPadrao) {
        setNfe({
            NFE_ALIQICMSCREDSN: valoresPadrao.PAR_CREDITOICMSSN || '0',
            NFE_BAIRRO: '',
            NFE_BAIXADATA: '',
            NFE_BAIXAPOR: '',
            NFE_BASECOFINS: '0',
            NFE_BASECOFINSST: '0',
            NFE_BASEIBSCBS: '0',
            NFE_BASEICMS: '0',
            NFE_BASEICMSST: '0',
            NFE_BASEII: '0',
            NFE_BASEIPI: '0',
            NFE_BASEIS: '0',
            NFE_BASEISS: '0',
            NFE_BASEPIS: '0',
            NFE_BASEPISST: '0',
            NFE_CBSCREDPRES: '0',
            NFE_CBSCREDPRESSUS: '0',
            NFE_CBSDEVOLUCAO: '0',
            NFE_CBSDIFERIMENTO: '0',
            NFE_CBSMONO: '0',
            NFE_CBSMONORETENCAO: '0',
            NFE_CBSMONORETIDO: '0',
            NFE_CBSVALOR: '0',
            NFE_CEP: '',
            NFE_CFOP: valoresPadrao.PAR_CFOPPADRAO || '',
            NFE_CFOPDESC: valoresPadrao.NAT_DESCRICAO || '',
            NFE_CIDADE: '',
            NFE_CIDADECODIGO: '',
            NFE_CNPJ: '',
            NFE_CODIGO: '',
            NFE_CODIMPORTACAO: '',
            NFE_CLIENTE: '',
            NFE_COMISSAO: '0',
            NFE_COMISSAOPOR: valoresPadrao.PAR_COMISSAOPOR || '',
            NFE_COMPLEMENTO: '',
            NFE_CONDICAO: '',
            NFE_CONDICAOMEMO: '',
            NFE_CONFERIDO: 'N',
            NFE_CONFERIDODATA: '',
            NFE_CONFERIDOPOR: '',
            NFE_CONTATO: '',
            NFE_CPF: '',
            NFE_CUSTOTOTAL: '0',
            NFE_DESCPORC: '0',
            NFE_DESCPORCCLIENTE: '0',
            NFE_DESCPORCCONDICAO: '0',
            NFE_DESCVALOR: '0',
            NFE_DESTACARIMPOSTOS: valoresPadrao.NAT_DESTACARIMPOSTOS || '',
            NFE_DIAPREFERENCIAL: '0',
            NFE_DTATUALIZACAO: '',
            NFE_DTCADASTRO: hoje,
            NFE_DTEMISSAO: hoje,
            NFE_DTPRESTSERVICO: hoje,
            NFE_DTSAIDA: hoje,
            NFE_ENDERECO: '',
            NFE_ENTRADASAIDA: valoresPadrao.NAT_ENTRADASAIDA || 'S',
            NFE_ENTREGUE: 'N',
            NFE_ESPECIE: valoresPadrao.PAR_ESPECIEPADRAO || '',
            NFE_ESTADO: '',
            NFE_ESTADOCODIGO: '',
            NFE_EXLOCAL: '',
            NFE_EXUFSAIDA: '',
            NFE_EXPEDIDOPOR: '',
            NFE_FONE1: '',
            NFE_FORMAPAGTO: '',
            NFE_FRETE: valoresPadrao.PAR_FRETEPORCONTA || '',
            NFE_GOVERNAMENTAL: '0 - NENHUM',
            NFE_GOVERNAMENTALALIQRED: '0',
            NFE_GOVERNAMENTALOP: '0 - NENHUM',
            NFE_IBSCREDPRES: '0',
            NFE_IBSCREDPRESSUS: '0',
            NFE_IBSMONO: '0',
            NFE_IBSMONORETENCAO: '0',
            NFE_IBSMONORETIDO: '0',
            NFE_IBSMUNDEVOLUCAO: '0',
            NFE_IBSMUNDIFERIMENTO: '0',
            NFE_IBSMUNVALOR: '0',
            NFE_IBSUFDEVOLUCAO: '0',
            NFE_IBSUFDIFERIMENTO: '0',
            NFE_IBSUFVALOR: '0',
            NFE_IBSVALOR: '0',
            NFE_IDESTRANGEIRO: '',
            NFE_IE: '',
            NFE_INFOADICFISCO: valoresPadrao.NAT_OBSERVACOES || '',
            NFE_INFOCOMPLEMENTAR: '',
            NFE_LACRES: '',
            NFE_LUCROPORC: '0',
            NFE_LUCROVALOR: '0',
            NFE_MANUAL: 'N',
            NFE_MARCA: valoresPadrao.PAR_MARCAPADRAO || '',
            NFE_MOVIMENTAESTOQUE: valoresPadrao.NAT_MOVIMENTAESTOQUE || '',
            NFE_MOVIMENTAFINANCEIRO: valoresPadrao.NAT_MOVIMENTAFINANCEIRO || '',
            NFE_NFE: '',
            NFE_NOME: '',
            NFE_NOTA: '',
            NFE_NOTACREDITO: '00 - NENHUM',
            NFE_NOTADEBITO: '00 - NENHUM',
            NFE_NUMERO: '',
            NFE_OBSERVACOES: '',
            NFE_PAIS: 'BRASIL',
            NFE_PAISCODIGO: '1058',
            NFE_PEDIDOCLIENTE: '',
            NFE_PESOBRUTO: '0',
            NFE_PESOLIQ: '0',
            NFE_REBOQUEPLACA: '',
            NFE_REBOQUEPLACAUF: '',
            NFE_REBOQUERNTC: '',
            NFE_REPRESENTANTE: '',
            NFE_RG: '',
            NFE_SEQUENCIAITEM: '0',
            NFE_STATUS: 'A',
            NFE_SUFRAMA: '',
            NFE_TABELAPRECO: 'V',
            NFE_TIPOATENDIMENTO: valoresPadrao.PAR_NFETIPOATENDIMENTO || '',
            NFE_TIPOCONSUMIDOR: valoresPadrao.PAR_NFETIPOCONSUMIDOR || '',
            NFE_TIPOOPERACAO: '1 - OPERACAO INTERNA',
            NFE_TOTALADUANA: '0',
            NFE_TOTALBRUTO: '0',
            NFE_TOTALCOFINS: '0',
            NFE_TOTALCOFINSST: '0',
            NFE_TOTALCOMISSAO: '0',
            NFE_TOTALFCP: '0',
            NFE_TOTALFCPST: '0',
            NFE_TOTALICMS: '0',
            NFE_TOTALICMSCREDSN: '0',
            NFE_TOTALICMSST: '0',
            NFE_TOTALICMSUFDEST: '0',
            NFE_TOTALICMSUFREMET: '0',
            NFE_TOTALII: '0',
            NFE_TOTALIOF: '0',
            NFE_TOTALIPI: '0',
            NFE_TOTALIS: '0',
            NFE_TOTALISS: '0',
            NFE_TOTALISSDEDUCAO: '0',
            NFE_TOTALISSDESCCOND: '0',
            NFE_TOTALISSDESCINCOND: '0',
            NFE_TOTALISSOUTROS: '0',
            NFE_TOTALISSRETENCAO: '0',
            NFE_TOTALITENS: '0',
            NFE_TOTALPIS: '0',
            NFE_TOTALPISST: '0',
            NFE_TOTALPRODUTOS: '0',
            NFE_TOTALSERVICOS: '0',
            NFE_TOTALTRIBUTOS: '0',
            NFE_TOTALTRIBUTOSEST: '0',
            NFE_TOTALTRIBUTOSFED: '0',
            NFE_TOTALTRIBUTOSIMP: '0',
            NFE_TOTALTRIBUTOSMUN: '0',
            NFE_TRANSPCIDADE: '',
            NFE_TRANSPCNPJ: '',
            NFE_TRANSPCPF: '',
            NFE_TRANSPEMAIL: '',
            NFE_TRANSPENDERECO: '',
            NFE_TRANSPESTADO: '',
            NFE_TRANSPFONE: '',
            NFE_TRANSPIE: '',
            NFE_TRANSPNOME: '',
            NFE_TRANSPORTADORA: '',
            NFE_USUARIO: '',
            NFE_VALORDESPACES: '0',
            NFE_VALORFRETE: '0',
            NFE_VALORSEGURO: '0',
            NFE_VALORTOTAL: '0',
            NFE_VALORTOTALRTC: '0',
            NFE_VEICULOPLACA: '',
            NFE_VEICULOPLACAUF: '',
            NFE_VEICULORNTC: '',
            NFE_VENDEDOR: '',
            NFE_VIAINTERNET: 'N',
            NFE_VIAINTERNETSTATUS: 'F',
            NFE_VOLUMES: '',
            NFE_VOLUMESNUM: '',
            // vazios: o Phill mantem os padroes do AfterInsert (parametros).
            NFE_FINALIDADE: '1 - NFE NORMAL',
            NFE_TIPOEMISSAO: valoresPadrao.PAR_NFETIPOEMISSAO || '',
            NFE_INTERMEDIADOR: '',
            NFE_INTERMEDIADORCNPJ: '',
            NFE_INTERMEDIADORCAD: '',
            NFE_MODELO: '',
            NFE_SERIE: '',
            NFE_BASEIRRF: '',
            NFE_TOTALIRRF: '',
        });
        setNfeItens([]);
    }

    function pesquisar() {
        setOperacao('listar');
        setListagem([]);
        setPagina(0);
        setFinal(false);
        gravarPesquisa(pesquisa);
        listar(0,false,true);
    };

    // Limpar: volta a pesquisa padrao (mes atual), grava e lista.
    function reset() {
        setPesquisa(pesquisaVazia);
        gravarPesquisa(pesquisaVazia);
        setOperacao('listar');
        setListagem([]);
        setPagina(0);
        setFinal(false);
        listar(0,false,true,pesquisaVazia);
    };

    async function getRegistro(codigo) {
        setCarregando(true);
        var formData = new FormData();
        formData.set('op','visualizar');
        formData.set('empresa',empresaSelecionada.value);
        formData.set('NFE_CODIGO',codigo);             
        try {
            const response = await Api.post('firenet/nfes',formData);
            if (response.data.erro==='N') {
                setNfe(response.data.msg);
                setNfeItens(response.data.msg.ITENS);
            } else {
                setOperacao('listar');
                response.data.token==='expirado'?logout():PettMensagem.erro('Ah nãooooo!',response.data.msg);
            }
            setCarregando(false);
        } catch (error) {
            tratarCatch('Nfes getRegistro',error,logout);
        }
    }

    async function novo() {
        registroNulo({});
        const formData = new FormData();
        formData.set('op','parametros');
        formData.set('empresa',empresaSelecionada.value);
        try {
            const response = await Api.post('firenet/nfes',formData);
            if (response.data.erro==="N") {
                registroNulo(response.data.msg);
                setOperacao('inserir');
                setDisableFields(false);
            } else {
                response.data.token==='expirado'?logout():PettMensagem.erro('Ah nãooooo!',response.data.msg);
            }
        } catch (error) {
            tratarCatch('Nfes novo',error,logout);
        }
    }

    function cancelarEdicao() {
        setOperacao('visualizar');
        setNfe(nfeOri); //Volta dados inalterados.
        setDisableFields(true);
    }

    function cancelarInsercao() {
        setOperacao('listar');
    }

    async function salvar() {
        const formData = new FormData();
        formData.set('op',operacao);
        formData.set('empresa',empresaSelecionada.value);
        formData.set('NFE_ALIQICMS',nfe.NFE_ALIQICMS || '');
        formData.set('NFE_CLIENTE',nfe.NFE_CLIENTE || '');
        formData.set('NFE_CODIGO',nfe.NFE_CODIGO || '');
        // formData.set('NFE_ALIQICMSCREDSN', nfe.NFE_ALIQICMSCREDSN || '');
        formData.set('NFE_BAIRRO', nfe.NFE_BAIRRO || '');
        // formData.set('NFE_BAIXADATA', nfe.NFE_BAIXADATA || '');
        // formData.set('NFE_BAIXAPOR', nfe.NFE_BAIXAPOR || '');
        // formData.set('NFE_BASECOFINS', nfe.NFE_BASECOFINS || '');
        // formData.set('NFE_BASECOFINSST', nfe.NFE_BASECOFINSST || '');
        // formData.set('NFE_BASEICMS', nfe.NFE_BASEICMS || '');
        // formData.set('NFE_BASEICMSST', nfe.NFE_BASEICMSST || '');
        // formData.set('NFE_BASEII', nfe.NFE_BASEII || '');
        // formData.set('NFE_BASEIPI', nfe.NFE_BASEIPI || '');
        // formData.set('NFE_BASEISS', nfe.NFE_BASEISS || '');
        // formData.set('NFE_BASEPIS', nfe.NFE_BASEPIS || '');
        // formData.set('NFE_BASEPISST', nfe.NFE_BASEPISST || '');
        formData.set('NFE_CEP', nfe.NFE_CEP || '');
        formData.set('NFE_CFOP', nfe.NFE_CFOP || '');
        formData.set('NFE_CFOPDESC', nfe.NFE_CFOPDESC || '');
        formData.set('NFE_CIDADE', nfe.NFE_CIDADE || '');
        formData.set('NFE_CIDADECODIGO', nfe.NFE_CIDADECODIGO || '');
        formData.set('NFE_CNPJ', nfe.NFE_CNPJ || '');
        formData.set('NFE_CODIGO', nfe.NFE_CODIGO || '');
        // formData.set('NFE_CODIMPORTACAO', nfe.NFE_CODIMPORTACAO || '');
        formData.set('NFE_CLIENTE', nfe.NFE_CLIENTE || '');
        formData.set('NFE_COMISSAO', nfe.NFE_COMISSAO || '');
        formData.set('NFE_COMISSAOPOR', nfe.NFE_COMISSAOPOR || '');
        formData.set('NFE_COMPLEMENTO', nfe.NFE_COMPLEMENTO || '');
        formData.set('NFE_CONDICAO', nfe.NFE_CONDICAO || '');
        // formData.set('NFE_CONDICAOMEMO', nfe.NFE_CONDICAOMEMO || '');
        // formData.set('NFE_CONFERIDO', nfe.NFE_CONFERIDO || '');
        // formData.set('NFE_CONFERIDODATA', nfe.NFE_CONFERIDODATA || '');
        // formData.set('NFE_CONFERIDOPOR', nfe.NFE_CONFERIDOPOR || '');
        formData.set('NFE_CONTATO', nfe.NFE_CONTATO || '');
        formData.set('NFE_CPF', nfe.NFE_CPF || '');
        // formData.set('NFE_CUSTOTOTAL', nfe.NFE_CUSTOTOTAL || '');
        formData.set('NFE_DESCPORC', nfe.NFE_DESCPORC || '');
        formData.set('NFE_DESCPORCCLIENTE', nfe.NFE_DESCPORCCLIENTE || '');
        formData.set('NFE_DESCPORCCONDICAO', nfe.NFE_DESCPORCCONDICAO || '');
        formData.set('NFE_DESCVALOR', nfe.NFE_DESCVALOR || '');
        formData.set('NFE_DESTACARIMPOSTOS', nfe.NFE_DESTACARIMPOSTOS || '');
        formData.set('NFE_DIAPREFERENCIAL', nfe.NFE_DIAPREFERENCIAL || '');
        formData.set('NFE_DTATUALIZACAO', nfe.NFE_DTATUALIZACAO || '');
        formData.set('NFE_DTCADASTRO', nfe.NFE_DTCADASTRO || '');
        formData.set('NFE_DTEMISSAO', formatarDataFb(nfe.NFE_DTEMISSAO) || '');
        formData.set('NFE_DTPRESTSERVICO', formatarDataFb(nfe.NFE_DTPRESTSERVICO) || '');
        formData.set('NFE_DTSAIDA', formatarDataFb(nfe.NFE_DTSAIDA) || '');
        formData.set('NFE_ENDERECO', nfe.NFE_ENDERECO || '');
        formData.set('NFE_ENTRADASAIDA', nfe.NFE_ENTRADASAIDA || '');
        // formData.set('NFE_ENTREGUE', nfe.NFE_ENTREGUE || '');
        formData.set('NFE_ESPECIE', nfe.NFE_ESPECIE || '');
        formData.set('NFE_ESTADO', nfe.NFE_ESTADO || '');
        formData.set('NFE_ESTADOCODIGO', nfe.NFE_ESTADOCODIGO || '');
        formData.set('NFE_EXLOCAL', nfe.NFE_EXLOCAL || '');
        formData.set('NFE_EXUFSAIDA', nfe.NFE_EXUFSAIDA || '');
        formData.set('NFE_EXPEDIDOPOR', nfe.NFE_EXPEDIDOPOR || '');
        formData.set('NFE_FONE1', nfe.NFE_FONE1 || '');
        formData.set('NFE_FORMAPAGTO', nfe.NFE_FORMAPAGTO || '');
        formData.set('NFE_FRETE', nfe.NFE_FRETE || '');
        formData.set('NFE_GOVERNAMENTAL', nfe.NFE_GOVERNAMENTAL || '');
        formData.set('NFE_GOVERNAMENTALALIQRED', nfe.NFE_GOVERNAMENTALALIQRED || '');
        formData.set('NFE_GOVERNAMENTALOP', nfe.NFE_GOVERNAMENTALOP || '');
        formData.set('NFE_IDESTRANGEIRO', nfe.NFE_IDESTRANGEIRO || '');
        formData.set('NFE_IE', nfe.NFE_IE || '');
        formData.set('NFE_INFOADICFISCO', nfe.NFE_INFOADICFISCO || '');
        formData.set('NFE_INFOCOMPLEMENTAR', nfe.NFE_INFOCOMPLEMENTAR || '');
        formData.set('NFE_LACRES', nfe.NFE_LACRES || '');
        // formData.set('NFE_LUCROPORC', nfe.NFE_LUCROPORC || '');
        // formData.set('NFE_LUCROVALOR', nfe.NFE_LUCROVALOR || '');
        // formData.set('NFE_MANUAL', nfe.NFE_MANUAL || '');
        formData.set('NFE_MARCA', nfe.NFE_MARCA || '');
        formData.set('NFE_MOVIMENTAESTOQUE', nfe.NFE_MOVIMENTAESTOQUE || '');
        formData.set('NFE_MOVIMENTAFINANCEIRO', nfe.NFE_MOVIMENTAFINANCEIRO || '');
        formData.set('NFE_NFE', nfe.NFE_NFE || '');
        formData.set('NFE_NOME', nfe.NFE_NOME || '');
        formData.set('NFE_NOTA', nfe.NFE_NOTA || '');
        formData.set('NFE_NOTACREDITO', nfe.NFE_NOTACREDITO || '');
        formData.set('NFE_NOTADEBITO', nfe.NFE_NOTADEBITO || '');
        formData.set('NFE_NUMERO', nfe.NFE_NUMERO || '');
        formData.set('NFE_OBSERVACOES', nfe.NFE_OBSERVACOES || '');
        formData.set('NFE_PAIS', nfe.NFE_PAIS || '');
        formData.set('NFE_PAISCODIGO', nfe.NFE_PAISCODIGO || '');
        formData.set('NFE_PEDIDOCLIENTE', nfe.NFE_PEDIDOCLIENTE || '');
        formData.set('NFE_PESOBRUTO', nfe.NFE_PESOBRUTO || '');
        formData.set('NFE_PESOLIQ', nfe.NFE_PESOLIQ || '');
        formData.set('NFE_REBOQUEPLACA', nfe.NFE_REBOQUEPLACA || '');
        formData.set('NFE_REBOQUEPLACAUF', nfe.NFE_REBOQUEPLACAUF || '');
        formData.set('NFE_REBOQUERNTC', nfe.NFE_REBOQUERNTC || '');
        formData.set('NFE_REPRESENTANTE', nfe.NFE_REPRESENTANTE || '');
        formData.set('NFE_RG', nfe.NFE_RG || '');
        formData.set('NFE_SEQUENCIAITEM', nfe.NFE_SEQUENCIAITEM || '');
        formData.set('NFE_STATUS', nfe.NFE_STATUS || '');
        formData.set('NFE_SUFRAMA', nfe.NFE_SUFRAMA || '');
        formData.set('NFE_TABELAPRECO', nfe.NFE_TABELAPRECO || '');
        formData.set('NFE_TIPOATENDIMENTO', nfe.NFE_TIPOATENDIMENTO || '');
        formData.set('NFE_TIPOCONSUMIDOR', nfe.NFE_TIPOCONSUMIDOR || '');
        formData.set('NFE_TIPOOPERACAO', nfe.NFE_TIPOOPERACAO || '');
        formData.set('NFE_TOTALADUANA', nfe.NFE_TOTALADUANA || '');
        // formData.set('NFE_TOTALBRUTO', nfe.NFE_TOTALBRUTO || '');
        // formData.set('NFE_TOTALCOFINS', nfe.NFE_TOTALCOFINS || '');
        // formData.set('NFE_TOTALCOFINSST', nfe.NFE_TOTALCOFINSST || '');
        // formData.set('NFE_TOTALCOMISSAO', nfe.NFE_TOTALCOMISSAO || '');
        // formData.set('NFE_TOTALFCP', nfe.NFE_TOTALFCP || '');
        // formData.set('NFE_TOTALFCPST', nfe.NFE_TOTALFCPST || '');
        // formData.set('NFE_TOTALICMS', nfe.NFE_TOTALICMS || '');
        // formData.set('NFE_TOTALICMSCREDSN', nfe.NFE_TOTALICMSCREDSN || '');
        // formData.set('NFE_TOTALICMSST', nfe.NFE_TOTALICMSST || '');
        // formData.set('NFE_TOTALICMSUFDEST', nfe.NFE_TOTALICMSUFDEST || '');
        // formData.set('NFE_TOTALICMSUFREMET', nfe.NFE_TOTALICMSUFREMET || '');
        // formData.set('NFE_TOTALII', nfe.NFE_TOTALII || '');
        formData.set('NFE_TOTALIOF', nfe.NFE_TOTALIOF || '');
        // formData.set('NFE_TOTALIPI', nfe.NFE_TOTALIPI || '');
        // formData.set('NFE_TOTALISS', nfe.NFE_TOTALISS || '');
        formData.set('NFE_TOTALISSDEDUCAO', nfe.NFE_TOTALISSDEDUCAO || '');
        formData.set('NFE_TOTALISSDESCCOND', nfe.NFE_TOTALISSDESCCOND || '');
        formData.set('NFE_TOTALISSDESCINCOND', nfe.NFE_TOTALISSDESCINCOND || '');
        formData.set('NFE_TOTALISSOUTROS', nfe.NFE_TOTALISSOUTROS || '');
        formData.set('NFE_TOTALISSRETENCAO', nfe.NFE_TOTALISSRETENCAO || '');
        // formData.set('NFE_TOTALITENS', nfe.NFE_TOTALITENS || '');
        // formData.set('NFE_TOTALPIS', nfe.NFE_TOTALPIS || '');
        // formData.set('NFE_TOTALPISST', nfe.NFE_TOTALPISST || '');
        // formData.set('NFE_TOTALPRODUTOS', nfe.NFE_TOTALPRODUTOS || '');
        // formData.set('NFE_TOTALSERVICOS', nfe.NFE_TOTALSERVICOS || '');
        // formData.set('NFE_TOTALTRIBUTOS', nfe.NFE_TOTALTRIBUTOS || '');
        // formData.set('NFE_TOTALTRIBUTOSEST', nfe.NFE_TOTALTRIBUTOSEST || '');
        // formData.set('NFE_TOTALTRIBUTOSFED', nfe.NFE_TOTALTRIBUTOSFED || '');
        // formData.set('NFE_TOTALTRIBUTOSIMP', nfe.NFE_TOTALTRIBUTOSIMP || '');
        // formData.set('NFE_TOTALTRIBUTOSMUN', nfe.NFE_TOTALTRIBUTOSMUN || '');
        // formData.set('NFE_TRANSPCIDADE', nfe.NFE_TRANSPCIDADE || '');
        // formData.set('NFE_TRANSPCNPJ', nfe.NFE_TRANSPCNPJ || '');
        // formData.set('NFE_TRANSPCPF', nfe.NFE_TRANSPCPF || '');
        // formData.set('NFE_TRANSPEMAIL', nfe.NFE_TRANSPEMAIL || '');
        // formData.set('NFE_TRANSPENDERECO', nfe.NFE_TRANSPENDERECO || '');
        // formData.set('NFE_TRANSPESTADO', nfe.NFE_TRANSPESTADO || '');
        // formData.set('NFE_TRANSPFONE', nfe.NFE_TRANSPFONE || '');
        // formData.set('NFE_TRANSPIE', nfe.NFE_TRANSPIE || '');
        // formData.set('NFE_TRANSPNOME', nfe.NFE_TRANSPNOME || '');
        formData.set('NFE_TRANSPORTADORA', nfe.NFE_TRANSPORTADORA || '');
        // formData.set('NFE_USUARIO', nfe.NFE_USUARIO || '');
        formData.set('NFE_VALORDESPACES', nfe.NFE_VALORDESPACES || '');
        formData.set('NFE_VALORFRETE', nfe.NFE_VALORFRETE || '');
        formData.set('NFE_VALORSEGURO', nfe.NFE_VALORSEGURO || '');
        // formData.set('NFE_VALORTOTAL', nfe.NFE_VALORTOTAL || '');
        formData.set('NFE_VEICULOPLACA', nfe.NFE_VEICULOPLACA || '');
        formData.set('NFE_VEICULOPLACAUF', nfe.NFE_VEICULOPLACAUF || '');
        formData.set('NFE_VEICULORNTC', nfe.NFE_VEICULORNTC || '');
        formData.set('NFE_VENDEDOR', nfe.NFE_VENDEDOR || '');
        // formData.set('NFE_VIAINTERNET', nfe.NFE_VIAINTERNET || '');
        // formData.set('NFE_VIAINTERNETSTATUS', nfe.NFE_VIAINTERNETSTATUS || '');
        formData.set('NFE_VOLUMES', nfe.NFE_VOLUMES || '');
        formData.set('NFE_VOLUMESNUM', nfe.NFE_VOLUMESNUM || '');
        formData.set('NFE_FINALIDADE', nfe.NFE_FINALIDADE || '');
        formData.set('NFE_TIPOEMISSAO', nfe.NFE_TIPOEMISSAO || '');
        formData.set('NFE_INTERMEDIADOR', nfe.NFE_INTERMEDIADOR || '');
        formData.set('NFE_INTERMEDIADORCNPJ', nfe.NFE_INTERMEDIADORCNPJ || '');
        formData.set('NFE_INTERMEDIADORCAD', nfe.NFE_INTERMEDIADORCAD || '');
        formData.set('NFE_MODELO', nfe.NFE_MODELO ?? '');
        formData.set('NFE_SERIE', nfe.NFE_SERIE ?? '');
        formData.set('NFE_BASEIRRF', nfe.NFE_BASEIRRF ?? '');
        formData.set('NFE_TOTALIRRF', nfe.NFE_TOTALIRRF ?? '');
        try {
            const response = await Api.post('firenet/nfes',formData);
            if (response.data.erro==='N') {
                let novaListagem = [];
                if (operacao==="inserir") { 
                    PettMensagem.sucesso('Yessss!','Venda cadastrada com sucesso.');
                    novaListagem.push(...listagem);
                    novaListagem.push(response.data.msg);
                    visualizar(response.data.msg.NFE_CODIGO);
                } else {
                    PettMensagem.sucesso('Yessss!','Venda atualizada com sucesso.');
                    novaListagem = listagem.filter(item => (String(item.NFE_CODIGO) !== String(nfe.NFE_CODIGO)));
                    novaListagem.unshift(response.data.msg); //adiciona no inicio da listagem.
                    visualizar(nfe.NFE_CODIGO);
                }
                
                //ordena a listagem.
                const novaListagemSort = novaListagem.sort(function(c1,c2) {
                    if (c1.CLI_NOME > c2.CLI_NOME) return  1;
                    if (c1.CLI_NOME < c2.CLI_NOME) return -1;
                    return 0;
                });
                
                setListagem(novaListagemSort);
            } 
            if (response.data.erro==='S') {
                response.data.token==='expirado'?logout():PettMensagem.erro('Ah nãooooo!',response.data.msg);
            }
        } catch (error) {
            tratarCatch('Nfes salvar',error,logout);
        }
    }

    async function editar(codigo) {
        setOperacao('atualizar');
        setDisableFields(false);
        getRegistro(codigo);
        setNfeOri(nfe);
    }

    async function visualizar(codigo) {
        setOperacao('visualizar');
        setDisableFields(true);
        getRegistro(codigo);
    }

    const onRowSelect = (event) => {
        visualizar(event.NFE_CODIGO);
        // toast.current.show({ severity: 'info', summary: 'Product Selected', detail: `Name: ${event.data.name}`, life: 3000 });
    };

    //para abrir o modal do item
    function novoItem() {
        setOperacaoItem('inserirItem');
        setNfeItem({
            NFI_CODIGO: '',
            NFI_CONSULTA: '',
            NFI_DESCRICAO: '',
            NFI_EXAME: '',
            NFI_SIGLA: '',
            NFI_VALOR: ''
        });
        setShowItem(true);
    }

    function editarItem(item1) {      
        setOperacaoItem('atualizarItem');
        setShowItem(true);
    }

    async function itemClose(item) {
        // if (typeof item === 'object' && item !== null) {
        if (Object.keys(item).length > 0) {
            setNfe(item);
            setNfeItens(item.ITENS);
        }
        setShowItem(false);
        setNfeItem({
            NFI_CODIGO: '',
        });
    }

    const onRowSelectItem = (event) => {
        const naImportacao = abrirNaImportacao.current;
        abrirNaImportacao.current = false;
        if (operacao==="visualizar") {
            setAbaItem(naImportacao ? ABA_IMPORTACAO : 0);
            setNfeItem(event);
            editarItem(event);
        }
    };

    // as adicoes sao gravadas na hora pelo NfesItens: so atualiza a quantidade na grade.
    function adicoesAlteradas(codigo, quantidade) {
        setNfeItens(prev => prev.map(i => String(i.NFI_CODIGO) === String(codigo) ? { ...i, ADICOES: quantidade } : i));
    }

    const bodyDI = (rowData) => {
        if (!String(rowData.NFI_DINUMERO ?? '').trim()) return null;
        const qtde = Number(rowData.ADICOES ?? 0);
        return (
            <span onClick={() => { abrirNaImportacao.current = true; }} style={{ cursor: 'pointer' }}>
                <PettBadge variant={qtde > 0 ? 'blue' : 'orange'} outline={qtde > 0} contador={false} title="Abrir as adições da DI do item">
                    {qtde > 0 ? `DI · ${qtde} ${qtde === 1 ? 'adição' : 'adições'}` : 'DI sem adição'}
                </PettBadge>
            </span>
        );
    };

    // Notas referenciadas: a lista vem no visualizar (REFERENCIADAS) e as ops devolvem a lista atualizada.
    const referenciadas = nfe.REFERENCIADAS ?? [];
    const finalidade = String(nfe.NFE_FINALIDADE ?? '').charAt(0);
    const exigeReferenciada = finalidade === '2' || finalidade === '4';
    const itensDiSemAdicao = nfeItens.filter(i => String(i.NFI_DINUMERO ?? '').trim() && !(Number(i.ADICOES ?? 0) > 0)).length;

    function referenciadasClose(lista) {
        setReferenciadaModal(null);
        if (Array.isArray(lista)) setNfe(prev => ({ ...prev, REFERENCIADAS: lista }));
    }

    async function excluirTodasReferenciadas() {
        if (!await PettMensagem.confirmar('Excluir todas as notas referenciadas?', referenciadas.length + ' nota(s) referenciada(s) desta NF-e.')) return;
        const formData = new FormData();
        formData.set('op', 'referenciadaexcluirtodas');
        formData.set('empresa', empresaSelecionada.value);
        formData.set('NFE_CODIGO', nfe.NFE_CODIGO);
        try {
            const response = await Api.post('firenet/nfes', formData);
            if (response.data.erro === 'S') throw response;
            referenciadasClose(response.data.msg ?? []);
        } catch (error) {
            tratarCatch('Nfes referenciadaexcluirtodas', error, logout);
        }
    }

    const rotuloTipoReferenciada = (tipo) => tiposReferenciada.find(t => t.valor === tipo)?.rotulo ?? tipo;

    // ###### FUNCOES (NF-e na SEFAZ) ######

    async function chamarFuncao(op, extras = {}) {
        const formData = new FormData();
        formData.set('op', op);
        formData.set('empresa', empresaSelecionada.value);
        for (const campo in extras) formData.set(campo, extras[campo] ?? '');
        const response = await Api.post('firenet/nfes', formData);
        if (response.data.erro==='S') throw response;
        return response.data;
    }

    // ###### EMISSAO NA SEFAZ ######

    // chama a op com a mensagem de espera; erro vai para o tratarCatch e devolve null.
    async function operacaoSefaz(op, espera, extras = {}) {
        PettMensagem.carregando('Processando...', espera);
        try {
            const data = await chamarFuncao(op, { NFE_CODIGO: nfe.NFE_CODIGO, ...extras });
            PettMensagem.fechar();
            return data.msg;
        } catch (error) {
            PettMensagem.fechar();
            tratarCatch('Nfes ' + op, error, logout);
            return null;
        }
    }

    async function enviarNfe() {
        const confirmou = await PettMensagem.confirmar('Enviar a NF-e?', 'A NF-e ' + nfe.NFE_CODIGO + ' será enviada para a SEFAZ.');
        if (!confirmou) return;
        const r = await operacaoSefaz('enviar', 'Enviando a NF-e para a SEFAZ...');
        if (!r) return;
        getRegistro(nfe.NFE_CODIGO);
        const linhas = [ 'Retorno: ' + r.CSTAT + ' - ' + r.MOTIVO ];
        if (r.PROTOCOLO) linhas.push('Protocolo: ' + r.PROTOCOLO, 'Data/hora: ' + r.PROTOCOLODH);
        if (r.ERROS) linhas.push('', r.ERROS);
        setRetornoSefaz({ titulo: r.AUTORIZADA === 'S' ? 'NF-e autorizada' : 'NF-e não autorizada', texto: linhas.join('\n') });
    }

    async function finalizarNfe() {
        const confirmou = await PettMensagem.confirmar('Finalizar a NF-e?', 'A NF-e ' + nfe.NFE_CODIGO + ' será finalizada: o pedido de venda é atualizado, o estoque é movimentado e as contas a receber são geradas.');
        if (!confirmou) return;
        const r = await operacaoSefaz('finalizar', 'Finalizando a NF-e...');
        if (!r) return;
        setNfe(r.NFE);
        setNfeItens(r.NFE.ITENS ?? []);
        setRetornoSefaz({ titulo: 'NF-e ' + nfe.NFE_CODIGO + ' finalizada', texto: r.LOG });
    }

    async function consultarNfe() {
        const r = await operacaoSefaz('consultar', 'Consultando a NF-e na SEFAZ...');
        if (!r) return;
        const linhas = [ r.MOTIVO ];
        if (r.PROTOCOLO) linhas.push('', 'Protocolo: ' + r.PROTOCOLO, 'Data/hora: ' + r.PROTOCOLODH);
        setRetornoSefaz({ titulo: 'Consulta da NF-e ' + nfe.NFE_CODIGO, texto: linhas.join('\n') });
    }

    async function recriarProcNfe() {
        const r = await operacaoSefaz('recriarprocnfe', 'Buscando o protocolo na SEFAZ...');
        if (!r) return;
        getRegistro(nfe.NFE_CODIGO);
        setRetornoSefaz({ titulo: 'XML procNFe recriado', texto: 'Mensagem retorno: ' + r.MOTIVO + '\nProtocolo: ' + r.PROTOCOLO });
    }

    // ###### CANCELAMENTO E INUTILIZACAO ######

    // ops cancelar, cancelardenegada e inutilizar: o retorno da SEFAZ e o log do estorno aparecem na janela do retorno.
    async function cancelarInutilizar(op, extras = {}) {
        const esperas = { cancelar: 'Cancelando a NF-e...', cancelardenegada: 'Consultando a NF-e na SEFAZ...', inutilizar: 'Inutilizando a NF-e na SEFAZ...' };
        const r = await operacaoSefaz(op, esperas[op], extras);
        if (!r) return false;
        getRegistro(nfe.NFE_CODIGO);
        const linhas = [ r.MOTIVO ];
        if (r.PROTOCOLO) linhas.push('Protocolo: ' + r.PROTOCOLO + ' - ' + r.PROTOCOLODH);
        if (r.LOG) linhas.push('', r.LOG);
        setRetornoSefaz({ titulo: 'NF-e ' + nfe.NFE_CODIGO + (op==='inutilizar' ? ' inutilizada' : ' cancelada'), texto: linhas.join('\n') });
        return true;
    }

    // CancelarNota1Click do Firenet: pede a justificativa. Se a nota ja tem o protocolo de cancelamento (o estorno falhou antes),
    // o Phill so refaz o estorno.
    async function cancelarNfe() {
        if (nfe.NFE_PROTOCOLOCANC) {
            const confirmou = await PettMensagem.confirmar('Refazer o estorno?', 'A NF-e ' + nfe.NFE_CODIGO + ' já foi cancelada na SEFAZ. O estorno do estoque, do financeiro e dos pontos será refeito.');
            if (confirmou) cancelarInutilizar('cancelar');
            return;
        }
        setJustificativa({ op: 'cancelar', TEXTO: '' });
    }

    async function cancelarDenegada() {
        const confirmou = await PettMensagem.confirmar('Cancelar NF-e denegada?', 'A NF-e ' + nfe.NFE_CODIGO + ' será consultada na SEFAZ e, se foi denegada, cancelada no sistema (com o estorno do estoque e do financeiro, se já foi finalizada).');
        if (confirmou) cancelarInutilizar('cancelardenegada');
    }

    async function confirmarJustificativa() {
        const texto = String(justificativa.TEXTO ?? '').replace(/\s+/g, ' ').trim();
        if (texto.length < 15) { PettMensagem.aviso('Ooops!', 'Informe a justificativa com no mínimo 15 caracteres.'); return; }
        if (await cancelarInutilizar(justificativa.op, { JUSTIFICATIVA: texto })) setJustificativa(null);
    }

    async function gravarProtocolo() {
        const r = await operacaoSefaz('protocolo', 'Gravando o protocolo...', protocolo);
        if (!r) return;
        setProtocolo(null);
        getRegistro(nfe.NFE_CODIGO);
        PettMensagem.sucesso('Yessss!', 'Protocolo gravado.');
    }

    async function recriarChave() {
        const confirmou = await PettMensagem.confirmar('Recriar chave de acesso?', 'A chave de acesso da NF-e '+nfe.NFE_CODIGO+' será criada de novo com a data de emissão, a série, o modelo e o tipo de emissão atuais.');
        if (!confirmou) return;
        try {
            const data = await chamarFuncao('recriarchave', { NFE_CODIGO: nfe.NFE_CODIGO });
            setNfe(prev => ({ ...prev, NFE_CHAVEACESSO: data.msg.NFE_CHAVEACESSO, NFE_CODIGONUMERICO: data.msg.NFE_CODIGONUMERICO }));
            PettMensagem.sucesso('Yessss!', 'Chave de acesso: '+data.msg.NFE_CHAVEACESSO);
        } catch (error) {
            tratarCatch('Nfes recriarchave', error, logout);
        }
    }

    // Alterna S/N do campo (ops movestoque, movfinanceiro e manual), como no FormNfe do Firenet; o Phill devolve a nota como o visualizar.
    async function alterarCampo(op, campo, pergunta) {
        const confirmou = await PettMensagem.confirmar('Confirma?', pergunta);
        if (!confirmou) return;
        try {
            const data = await chamarFuncao(op, { NFE_CODIGO: nfe.NFE_CODIGO });
            setNfe(data.msg);
            setNfeItens(data.msg.ITENS ?? []);
            PettMensagem.sucesso('Yessss!', 'Campo alterado para '+(data.msg[campo]==='S' ? 'Sim' : 'Não')+'.');
        } catch (error) {
            tratarCatch('Nfes '+op, error, logout);
        }
    }

    async function consultarStatus() {
        PettMensagem.carregando('Consultando a SEFAZ...');
        try {
            const data = await chamarFuncao('status');
            PettMensagem.fechar();
            PettMensagem.info('Status do serviço ('+(data.AMBIENTE ?? '')+')', data.msg);
        } catch (error) {
            PettMensagem.fechar();
            tratarCatch('Nfes status', error, logout);
        }
    }

    // DANFE (op danfe): abre o PDF ou baixa ("Salvar PDF DANFE como..." do Firenet).
    async function danfe(baixar) {
        PettMensagem.carregando('Processando...', 'Gerando o DANFE...');
        try {
            const data = await chamarFuncao('danfe', { NFE_CODIGO: nfe.NFE_CODIGO });
            PettMensagem.fechar();
            if (baixar) baixarBase64(data.msg, 'NFe-' + nfe.NFE_CODIGO + '.pdf', 'application/pdf');
            else pdfViewer(data.msg);
        } catch (error) {
            PettMensagem.fechar();
            tratarCatch('Nfes danfe', error, logout);
        }
    }

    // etiqueta para embalagem do pedido de venda da nota (EtiquetaParaEmbalagem1Click do FormNfe): pelo Rocker.
    async function etiquetaEmbalagem() {
        if (!await PettMensagem.confirmar('Etiquetas', 'Imprimir etiqueta para embalagem?')) return;
        PettMensagem.carregando('Processando...', 'Imprimindo as etiquetas...');
        try {
            const total = await imprimirEtiquetasPPLB('firenet/nfes', { empresa: empresaSelecionada.value, NFE_CODIGO: nfe.NFE_CODIGO });
            PettMensagem.fechar();
            PettMensagem.sucesso('Yessss!', total + (total===1 ? ' etiqueta enviada' : ' etiquetas enviadas') + ' para a impressora.');
        } catch (error) {
            PettMensagem.fechar();
            if (error instanceof Error) PettMensagem.erro('Ah não!', error.message);
            else tratarCatch('Nfes etiquetapplb', error, logout);
        }
    }

    async function baixarZip() {
        PettMensagem.carregando('Processando...', 'Gerando o ZIP dos XMLs...');
        try {
            const data = await chamarFuncao('zip', { NFE_CODIGO: nfe.NFE_CODIGO });
            PettMensagem.fechar();
            baixarBase64(data.msg.ARQUIVO, data.msg.NOME, 'application/zip');
        } catch (error) {
            PettMensagem.fechar();
            tratarCatch('Nfes zip', error, logout);
        }
    }

    // ###### ENVIO POR E-MAIL E WHATSAPP ######
    // EnviarNFePorEmail1Click/EnviarNFePorWhatsApp1Click do Firenet: so NF-e autorizada e finalizada ou cancelada. Vao o DANFE, o XML
    // e, se as contas a receber da nota tiverem boleto, o PDF dos boletos.
    async function enviarEmail() {
        PettMensagem.carregando('Processando...', 'Preparando o e-mail com o DANFE e o XML...');
        try {
            const data = await chamarFuncao('email', { NFE_CODIGO: nfe.NFE_CODIGO });
            PettMensagem.fechar();
            const anexos = (data.msg.ANEXOS ?? []).map(a => new File([base64ParaBytes(a.ARQUIVO)], a.NOME, { type: a.TIPO }));
            setEnvioEmail({ inicial: data.msg.EMAIL, anexos });
        } catch (error) {
            PettMensagem.fechar();
            tratarCatch('Nfes email', error, logout);
        }
    }

    async function enviarWhatsApp() {
        PettMensagem.carregando('Processando...', 'Preparando o envio...');
        try {
            const data = await chamarFuncao('whatsapp', { NFE_CODIGO: nfe.NFE_CODIGO });
            PettMensagem.fechar();
            // sem o assunto padrao (PAR_NFEZAPASSUNTO), uma mensagem simples.
            const mensagem = data.msg.MENSAGEM || ('Olá, ' + (nfe.NFE_NOME || '') + '!\nSegue a NF-e ' + nfe.NFE_CODIGO + '.');
            setEnvioWhatsApp({ ...data.msg, MENSAGEM: mensagem });
        } catch (error) {
            PettMensagem.fechar();
            tratarCatch('Nfes whatsapp', error, logout);
        }
    }

    const podeEnviarCliente = !!nfe.NFE_PROTOCOLO && (nfe.NFE_STATUS==="F" || nfe.NFE_STATUS==="C");
    const menuEnviar = [
        { rotulo: 'NF-e por e-mail', onClick: enviarEmail, disabled: !podeEnviarCliente },
        { rotulo: 'NF-e por WhatsApp', onClick: enviarWhatsApp, disabled: !podeEnviarCliente },
    ];

    // Depois de autorizada (protocolo), finalizada, cancelada ou inutilizada, a NF-e não pode mais ser alterada.
    const nfeAberta = nfe.NFE_STATUS==="A" && !nfe.NFE_PROTOCOLO;
    const visualizando = operacao==="visualizar";
    const podeRecriarChave = visualizando && nfeAberta;
    const podeEnviar = visualizando && nfeAberta;
    const podeInformarProtocolo = visualizando && nfe.NFE_STATUS!=="F" && nfe.NFE_STATUS!=="C" && !nfe.NFE_PROTOCOLO;
    const podeFinalizar = visualizando && nfe.NFE_STATUS==="A" && !!nfe.NFE_PROTOCOLO;

    // SEFAZ: o que vai e volta da SEFAZ para esta nota (a transmissao e a finalizacao sao botoes proprios).
    const menuSefaz = [
        { rotulo: 'Consultar NF-e na SEFAZ', onClick: consultarNfe, disabled: !visualizando || !nfe.NFE_CHAVEACESSO },
        { rotulo: 'Informar protocolo de autorização', onClick: () => setProtocolo({ PROTOCOLO: '', DATAHORA: '' }), disabled: !podeInformarProtocolo },
        { divisor: true },
        { rotulo: 'Cancelar NF-e', onClick: cancelarNfe, disabled: !(visualizando && nfe.NFE_STATUS==="F") },
        { rotulo: 'Cancelar NF-e denegada', onClick: cancelarDenegada, disabled: !(visualizando && nfe.NFE_CHAVEACESSO && nfe.NFE_STATUS!=="C" && nfe.NFE_STATUS!=="I") },
        { rotulo: 'Inutilizar NF-e', onClick: () => setJustificativa({ op: 'inutilizar', TEXTO: '' }), disabled: !(visualizando && nfeAberta && nfe.NFE_CHAVEACESSO) },
        { rotulo: 'Cartas de correção', onClick: () => setShowCCe(true), disabled: !(visualizando && nfe.NFE_STATUS==="F") },
    ];

    // XML: arquivos desta nota no servidor.
    const menuXml = [
        { rotulo: 'Arquivos XML da NF-e', onClick: () => setShowArquivos(true), disabled: !visualizando },
        { rotulo: 'Baixar ZIP dos XMLs da NF-e', onClick: baixarZip, disabled: !visualizando || nfe.NFE_STATUS==="A" },
        { rotulo: 'Recriar XML procNFe', onClick: recriarProcNfe, disabled: !visualizando },
    ];

    // Utilitarios: o que nao depende da nota aberta (aparece tambem na listagem).
    const menuUtilitarios = [
        { rotulo: 'Inutilização de faixa de NF-e', onClick: () => navigate('/nfesinutilizadas') },
        { rotulo: 'Zipar arquivos XML', onClick: () => setShowZipar(true) },
        { rotulo: 'Consultar status do serviço', onClick: consultarStatus },
    ];

    // Funcoes: ajustes e consultas internas da nota.
    const menuFuncoes = [
        { rotulo: 'Recriar chave de acesso', onClick: recriarChave, disabled: !podeRecriarChave },
        { rotulo: 'Alterar campo movimentação estoque', disabled: !(visualizando && nfe.NFE_STATUS==="A"),
          onClick: () => alterarCampo('movestoque', 'NFE_MOVIMENTAESTOQUE', 'Deseja alterar o campo Mov. Estoque para '+(nfe.NFE_MOVIMENTAESTOQUE==='S' ? 'Não' : 'Sim')+'?') },
        { rotulo: 'Alterar campo movimentação financeiro', disabled: !(visualizando && nfe.NFE_STATUS==="A"),
          onClick: () => alterarCampo('movfinanceiro', 'NFE_MOVIMENTAFINANCEIRO', 'Deseja alterar o campo Mov. Financeiro para '+(nfe.NFE_MOVIMENTAFINANCEIRO==='S' ? 'Não' : 'Sim')+'?') },
        { rotulo: nfe.NFE_MANUAL==='S' ? 'Alterar cálculos para automático' : 'Alterar cálculos para manual', disabled: !(visualizando && nfeAberta),
          onClick: () => alterarCampo('manual', 'NFE_MANUAL', nfe.NFE_MANUAL==='S' ? 'Alterar a forma de cálculo dos valores da nota para automático?' : 'Alterar a forma de cálculo dos valores da nota para manual?') },
        { divisor: true },
        { rotulo: 'Localizar a NF-e no contas a receber', onClick: () => setMovimentos('receber'), disabled: !visualizando || nfe.NFE_STATUS==="A" },
        { rotulo: 'Localizar a NF-e na movimentação do estoque', onClick: () => setMovimentos('estoque'), disabled: !visualizando || nfe.NFE_STATUS==="A" },
        { divisor: true },
        { rotulo: 'Gerar boletos', onClick: () => setShowGerarBoletos(true), disabled: !(visualizando && nfe.NFE_STATUS==="F") },
    ];

    // menu Itens do FormNfe: as ops devolvem a NF-e (visualizar).
    async function funcoesItens(op, pergunta) {
        if (!await PettMensagem.confirmar('Itens da NF-e', pergunta)) return;
        const formData = new FormData();
        formData.set('op', op);
        formData.set('empresa', empresaSelecionada.value);
        formData.set('NFE_CODIGO', nfe.NFE_CODIGO);
        try {
            const response = await Api.post('firenet/nfes', formData);
            if (response.data.erro === 'S') throw response;
            setNfe(response.data.msg);
            setNfeItens(response.data.msg.ITENS ?? []);
        } catch (error) {
            tratarCatch('Nfes ' + op, error, logout);
        }
    }

    const quantidadeTotal = nfeItens.reduce((soma, i) => soma + Number(i.NFI_QUANTIDADE ?? 0), 0);

    const menuImprimir = [
        { rotulo: 'DANFE', onClick: () => danfe(false) },
        { rotulo: 'Baixar PDF do DANFE', onClick: () => danfe(true) },
        { divisor: true },
        { rotulo: 'Etiqueta para Embalagem (impressora de etiquetas)', onClick: etiquetaEmbalagem, disabled: !nfe.NFE_VENDA },
    ];

    const bodyStatus = (rowData) => {
        return (
            <React.Fragment>
                <PettIf condicional={rowData.NFE_STATUS==='A'}>
                    <PettBadge variant="blue">ABERTO</PettBadge>
                </PettIf>
                <PettIf condicional={rowData.NFE_STATUS==='F'}>
                    <PettBadge variant="green">FINALIZADO</PettBadge>
                </PettIf>
                <PettIf condicional={rowData.NFE_STATUS==='C'}>
                    <PettBadge variant="red">CANCELADO</PettBadge>
                </PettIf>
                <PettIf condicional={rowData.NFE_STATUS==='I'}>
                    <PettBadge variant="yellow">INUTILIZADO</PettBadge>
                </PettIf>
            </React.Fragment>
        );
    }

    return <>
        <BarraSuperior />
        <BarraOpcoes titulo="Notas Fiscais Eletrônicas" linkBack="/">
            <PettButton caption="Localizar"  icone="search"      click={pesquisar}                          condicional={operacao==="visualizar"}/>
            <PettButton caption="Novo"       icone="plus"        click={novo}                               condicional={operacao==="visualizar" || operacao==="listar"}/>
            <PettButton caption="Editar"     icone="pencil"      click={ () => editar(nfe.NFE_CODIGO) } condicional={visualizando && nfeAberta}/>
            <PettButton caption="Salvar"     icone="checkmark"   click={salvar} condicional={operacao==="inserir" || operacao==="atualizar"}/>
            <PettButton caption="Cancelar"   icone="cancel"      click={cancelarInsercao} condicional={operacao==="inserir"}/>
            <PettButton caption="Cancelar"   icone="cancel"      click={cancelarEdicao}   condicional={operacao==="atualizar"}/>
            <PettButton caption="Transmitir" icone="upload_to_cloud" click={enviarNfe}    condicional={podeEnviar}/>
            <PettButton caption="Finalizar"  icone="done"        click={finalizarNfe}     condicional={podeFinalizar}/>
            <PettButton caption="Imprimir"   icone="print"       menu={menuImprimir}      condicional={operacao==="visualizar"}/>
            <PettButton caption="Relatórios" icone="print"       click={ () => setShowRelatorios(true) } condicional={operacao==="visualizar" || operacao==="listar"}/>
            <PettButton caption="Enviar"     icone="paper_plane" menu={menuEnviar}        condicional={operacao==="visualizar"}/>
            <PettButton caption="SEFAZ"      icone="nfe"         menu={menuSefaz}         condicional={operacao==="visualizar"}/>
            <PettButton caption="XML"        icone="folder"      menu={menuXml}           condicional={operacao==="visualizar"}/>
            <PettButton caption="Funções"    icone="menu"        menu={menuFuncoes}       condicional={operacao==="visualizar"}/>
            <PettButton caption="Utilitários" icone="gear"       menu={menuUtilitarios}   condicional={operacao==="visualizar" || operacao==="listar"}/>
            <AtualizadoPor usuario={nfe.NFE_USUARIO} data={nfe.NFE_DTATUALIZACAO} hora={nfe.NFE_HRATUALIZACAO} condicional={operacao==="visualizar"}/>
        </BarraOpcoes>

        <PettIf condicional={homologacao}>
            <div className="container-fluid pt-3">
                <PettAlert variant="orange" titulo="Ambiente de homologação">
                    A NF-e está configurada para o ambiente de homologação (testes): as notas transmitidas não têm valor fiscal.
                </PettAlert>
            </div>
        </PettIf>

        <PettIf condicional={operacao==="inserir" || operacao==="atualizar" || operacao==="visualizar"}>
            <ColunaCentral left="false" right="false" className="container-fluid pt-3">
                <Loading status={carregando}/>
                <PettIf condicional={!carregando}>
                    <div className="row g-1">
                        <div className="col-lg-2 col-md-4 col-sm-6 fs-6">Código: <span className="fw-bold">{nfe.NFE_CODIGO}</span></div>
                        <div className="col-lg-2 col-md-4 col-sm-6 fs-6">Pedido: <span className="fw-bold">{nfe.NFE_VENDA}</span></div>
                        <div className="col-lg-2 col-md-4 col-sm-6 fs-6">Emissão: <span className="fw-bold">{formatarDataStr(nfe.NFE_DTEMISSAO)}</span></div>
                        <div className="col-lg-2 col-md-4 col-sm-6 fs-6">Status:&nbsp;
                            <PettIf condicional={nfe.NFE_STATUS==='A'}><PettBadge variant="blue">ABERTO</PettBadge></PettIf>
                            <PettIf condicional={nfe.NFE_STATUS==='C'}><PettBadge variant="red">CANCELADO</PettBadge></PettIf>
                            <PettIf condicional={nfe.NFE_STATUS==='F'}><PettBadge variant="green">FINALIZADO</PettBadge></PettIf>
                            <PettIf condicional={nfe.NFE_STATUS==='I'}><PettBadge variant="yellow">INUTILIZADO</PettBadge></PettIf>
                        </div>
                        <div className="col-lg-2 col-md-4 col-sm-6 fs-6">Entrada/Saída:&nbsp;
                            <PettIf condicional={nfe.NFE_ENTRADASAIDA==='E'}><PettBadge variant="blue">ENTRADA</PettBadge></PettIf>
                            <PettIf condicional={nfe.NFE_ENTRADASAIDA==='S'}><PettBadge variant="green">SAÍDA</PettBadge></PettIf>
                        </div>
                        <div className="col-lg-2 col-md-4 col-sm-6 fs-6">Mov. Estoque:&nbsp;
                            <PettIf condicional={nfe.NFE_MOVIMENTAESTOQUE==='S'}><PettBadge variant="green">SIM</PettBadge></PettIf>
                            <PettIf condicional={nfe.NFE_MOVIMENTAESTOQUE==='N'}><PettBadge variant="red">NÃO</PettBadge></PettIf>
                        </div>
                        <div className="col-lg-2 col-md-4 col-sm-6 fs-6">Mov. Financeiro:&nbsp;
                            <PettIf condicional={nfe.NFE_MOVIMENTAFINANCEIRO==='S'}><PettBadge variant="green">SIM</PettBadge></PettIf>
                            <PettIf condicional={nfe.NFE_MOVIMENTAFINANCEIRO==='N'}><PettBadge variant="red">NÃO</PettBadge></PettIf>
                        </div>
                        <div className="col-lg-2 col-md-4 col-sm-6 fs-6">Modo Manual:&nbsp;
                            <PettIf condicional={nfe.NFE_MANUAL==='S'}><PettBadge variant="red">SIM</PettBadge></PettIf>
                            <PettIf condicional={nfe.NFE_MANUAL==='N'}><PettBadge variant="green">NÃO</PettBadge></PettIf>
                        </div>
                        <div className="col-lg-2 col-md-4 col-sm-6 fs-6">Qtde CCe: <span className="fw-bold">{nfe.NFE_TOTALCCE}</span></div>
                        <div className="col-lg-2 col-md-4 col-sm-6 fs-6">Tabela: <span className="fw-bold">{nfe.NFE_TABELAPRECO}</span></div>
                        <div className="col-lg-2 col-md-4 col-sm-6 fs-6">Valor Total: <span className="fw-bold text-primary">{formatarMoedaStr(nfe.NFE_VALORTOTAL)}</span></div>
                        <div className="col-lg-2 col-md-4 col-sm-6 fs-6">Valor Total RTC: <span className="fw-bold text-primary">{formatarMoedaStr(nfe.NFE_VALORTOTALRTC)}</span></div>
                       
                        <div className="col-lg-12 col-md-4 col-sm-6 fs-6">Cliente: <span className="fw-bold">{nfe.NFE_CLIENTE+' - '+nfe.NFE_NOME}</span></div>
                    </div>

                    <PettTab className="mb-5 mt-3">
                        <PettTabPanel header="Geral">
                            <div className="row mb-3 g-1">
                                <PettFieldLoc size="col-lg-2 col-md-2 col-sm-12" label="CLIENTE" name="NFE_CLIENTE" value={String(nfe.NFE_CLIENTE)} set={setNfe} onClick={() => setShowClientesLoc(true)} onBlur={(e) => localizar(CLIENTES, e.target.value, setNfe, mapaClientes)} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldText size="col-lg-4 col-md-4 col-sm-12" label="CLIENTE" name="NFE_NOME" value={nfe.NFE_NOME} readOnly disabled/>
                                <PettFieldLoc size="col-lg-2 col-md-2 col-sm-12" label="CFOP" name="NFE_CFOP" value={nfe.NFE_CFOP} set={setNfe} onClick={() => setShowNaturezasLoc(true)} onBlur={(e) => localizar(NATUREZAS, e.target.value, setNfe, mapaNaturezas)} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldText size="col-lg-4 col-md-4 col-sm-12" label="DESCRIÇÃO CFOP" name="NFE_CFOPDESC" value={nfe.NFE_CFOPDESC} readOnly disabled/>
                                <PettFieldLoc size="col-lg-2 col-md-2 col-sm-12" label="VENDEDOR" name="NFE_VENDEDOR" value={nfe.NFE_VENDEDOR} set={setNfe} onClick={() => setShowVendedoresLoc(true)} onBlur={(e) => localizar(VENDEDORES, e.target.value, setNfe, mapaVendedores)} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldText size="col-lg-4 col-md-4 col-sm-12" label="NOME VENDEDOR" name="VEN_NOME" value={nfe.VEN_NOME} readOnly disabled/>
                                <PettFieldLoc size="col-lg-2 col-md-2 col-sm-12" label="EXPEDIDO POR" name="NFE_EXPEDIDOPOR" value={nfe.NFE_EXPEDIDOPOR} set={setNfe} onClick={() => setShowExpedidoresLoc(true)} onBlur={(e) => localizar(VENDEDORES, e.target.value, setNfe, mapaExpedidores)} readOnly={disableFields} disabled={disableFields}/>                          
                                <PettFieldText size="col-lg-4 col-md-4 col-sm-12" label="NOME EXPEDIDO POR" name="VEN_NOME1" value={nfe.VEN_NOME1} readOnly disabled/>
                                <PettFieldLoc size="col-lg-2 col-md-2 col-sm-12" label="REPRESENTANTE" name="NFE_REPRESENTANTE" value={nfe.NFE_REPRESENTANTE} set={setNfe} onClick={() => setShowRepresentantesLoc(true)} onBlur={(e) => localizar(VENDEDORES, e.target.value, setNfe, mapaRepresentantes)} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldText size="col-lg-4 col-md-4 col-sm-12" label="NOME REPRESENTANTE" name="VEN_NOME2" value={nfe.VEN_NOME2} readOnly disabled/>
                                <PettFieldDate size="col-lg-2 col-md-3 col-sm-6" label="DATA EMISSÃO" name="NFE_DTEMISSAO" value={nfe.NFE_DTEMISSAO} set={setNfe} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldDrop size="col-lg-3 col-md-4 col-sm-6" label="FINALIDADE" name="NFE_FINALIDADE" value={nfe.NFE_FINALIDADE} set={setNfe} options={selectFinalidadeNfe} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldDrop size="col-lg-3 col-md-5 col-sm-12" label="TIPO EMISSÃO" name="NFE_TIPOEMISSAO" value={nfe.NFE_TIPOEMISSAO} set={setNfe} options={selectTipoEmissaoNfe} readOnly={disableFields} disabled={disableFields}/>
                            </div>
                            <strong>Destinatário</strong> <span className="small">(copiado do cadastro do cliente ao salvar)</span>
                            <div className="row mb-3 g-1 pt-1">
                                <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="CNPJ" name="NFE_CNPJ" value={nfe.NFE_CNPJ} readOnly disabled/>
                                <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="CPF" name="NFE_CPF" value={nfe.NFE_CPF} readOnly disabled/>
                                <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="INSCRIÇÃO ESTADUAL" name="NFE_IE" value={nfe.NFE_IE} readOnly disabled/>
                                <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="RG" name="NFE_RG" value={nfe.NFE_RG} readOnly disabled/>
                                <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="FONE" name="NFE_FONE1" value={nfe.NFE_FONE1} readOnly disabled/>
                                <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="SUFRAMA" name="NFE_SUFRAMA" value={nfe.NFE_SUFRAMA} readOnly disabled/>
                                <PettFieldText size="col-lg-5 col-md-6 col-sm-12" label="ENDEREÇO" name="NFE_ENDERECO" value={nfe.NFE_ENDERECO} readOnly disabled/>
                                <PettFieldText size="col-lg-1 col-md-2 col-sm-4" label="NÚMERO" name="NFE_NUMERO" value={nfe.NFE_NUMERO} readOnly disabled/>
                                <PettFieldText size="col-lg-3 col-md-4 col-sm-8" label="COMPLEMENTO" name="NFE_COMPLEMENTO" value={nfe.NFE_COMPLEMENTO} readOnly disabled/>
                                <PettFieldText size="col-lg-3 col-md-4 col-sm-12" label="BAIRRO" name="NFE_BAIRRO" value={nfe.NFE_BAIRRO} readOnly disabled/>
                                <PettFieldText size="col-lg-3 col-md-4 col-sm-8" label="CIDADE" name="NFE_CIDADE" value={nfe.NFE_CIDADE} readOnly disabled/>
                                <PettFieldText size="col-lg-2 col-md-2 col-sm-4" label="CÓD. CIDADE" name="NFE_CIDADECODIGO" value={nfe.NFE_CIDADECODIGO} readOnly disabled/>
                                <PettFieldText size="col-lg-1 col-md-2 col-sm-4" label="UF" name="NFE_ESTADO" value={nfe.NFE_ESTADO} readOnly disabled/>
                                <PettFieldText size="col-lg-2 col-md-2 col-sm-4" label="CEP" name="NFE_CEP" value={nfe.NFE_CEP} readOnly disabled/>
                                <PettFieldText size="col-lg-2 col-md-2 col-sm-4" label="PAÍS" name="NFE_PAIS" value={nfe.NFE_PAIS} readOnly disabled/>
                            </div>
                            <div className="row mb-3 g-1">
                                <PettFieldText size="col-lg-3 col-md-3 col-sm-6" label="CONTATO" name="NFE_CONTATO" value={nfe.NFE_CONTATO} set={setNfe} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldDrop size="col-lg-3 col-md-3 col-sm-6" label="TIPO ATENDIMENTO" name="NFE_TIPOATENDIMENTO" value={nfe.NFE_TIPOATENDIMENTO} set={setNfe} options={selectTipoAtendimento} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldDrop size="col-lg-3 col-md-3 col-sm-6" label="TIPO OPERAÇÃO" name="NFE_TIPOOPERACAO" value={nfe.NFE_TIPOOPERACAO} set={setNfe} options={selectTipoOperacao} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldDrop size="col-lg-3 col-md-3 col-sm-6" label="TIPO CONSUMIDOR" name="NFE_TIPOCONSUMIDOR" value={nfe.NFE_TIPOCONSUMIDOR} set={setNfe} options={selectTipoConsumidor} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="PEDIDO CLIENTE" name="NFE_PEDIDOCLIENTE" value={nfe.NFE_PEDIDOCLIENTE} set={setNfe} readOnly={disableFields} disabled={disableFields}/>
                                {/* <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="ENTRADA/SAÍDA" name="NFE_ENTRADASAIDA" value={nfe.NFE_ENTRADASAIDA} readOnly disabled/> */}
                                {/* <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="MOV. ESTOQUE" name="NFE_MOVIMENTAESTOQUE" value={nfe.NFE_MOVIMENTAESTOQUE} readOnly disabled/> */}
                                {/* <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="MOV. FINANCEIRO" name="NFE_MOVIMENTAFINANCEIRO" value={nfe.NFE_MOVIMENTAFINANCEIRO} readOnly disabled/> */}
                                <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="DATA CADASTRO" name="NFE_DTCADASTRO" value={formatarDataStr(nfe.NFE_DTCADASTRO)} readOnly disabled/>
                                {/* <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="ENTREGUE" name="NFE_ENTREGUE" value={nfe.NFE_ENTREGUE} readOnly disabled/> */}
                                <PettFieldDate size="col-lg-2 col-md-4 col-sm-6" label="DATA SAÍDA" name="NFE_DTSAIDA" value={nfe.NFE_DTSAIDA} set={setNfe} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="DATA BAIXA" name="NFE_BAIXADATA" value={formatarDataStr(nfe.NFE_BAIXADATA)} readOnly disabled/>
                                <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="BAIXADO POR" name="NFE_BAIXAPOR" value={nfe.NFE_BAIXAPOR} readOnly disabled/>
                                <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="CONFERIDO EM" name="NFE_CONFERIDODATA" value={formatarDataStr(nfe.NFE_CONFERIDODATA)} readOnly disabled/>
                                <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="CONFERIDO POR" name="NFE_CONFERIDOPOR" value={nfe.NFE_CONFERIDOPOR} readOnly disabled/>
                                <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="MANUAL" name="NFE_MANUAL" value={nfe.NFE_MANUAL} readOnly disabled/>
                                {/* <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="VIA INTERNET" name="NFE_VIAINTERNET" value={nfe.NFE_VIAINTERNET} readOnly disabled/> */}
                                {/* <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="VIA INTERNET STATUS" name="NFE_VIAINTERNETSTATUS" value={nfe.NFE_VIAINTERNETSTATUS} readOnly disabled/> */}
                                <PettFieldTextArea size="col-lg-12 col-md-12 col-sm-12" label="OBSERVAÇÕES" name="NFE_OBSERVACOES" value={nfe.NFE_OBSERVACOES} set={setNfe} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldTextArea size="col-lg-12 col-md-12 col-sm-12" label="INFORMAÇÕES ADICIONAIS FISCO" name="NFE_INFOADICFISCO" value={nfe.NFE_INFOADICFISCO} set={setNfe} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldTextArea size="col-lg-12 col-md-12 col-sm-12" label="INFORMAÇÕES COMPLEMENTARES" name="NFE_INFOCOMPLEMENTAR" value={nfe.NFE_INFOCOMPLEMENTAR} set={setNfe} readOnly={disableFields} disabled={disableFields}/>
                            </div>

                            <div className="box shadow-sm">
                                <PettIf condicional={visualizando && nfeAberta}>
                                    <div className="d-flex flex-wrap align-items-center gap-1">
                                        <PettButton caption="Inserir Item" icone="plus" click={novoItem} />
                                        <PettButton caption="Atualizar Itens" icone="synchronize" click={() => setShowAtualizarItens(true)} condicional={nfeItens.length > 0}/>
                                        <PettButton caption="Reordenar" icone="numbers" condicional={nfeItens.length > 0}
                                            click={() => funcoesItens('reordenaritens', 'Renumerar a sequência dos itens pela ordem de inclusão?')}/>
                                        <PettButton caption="Excluir Todos" icone="trash_can" condicional={nfeItens.length > 0}
                                            click={() => funcoesItens('excluiritens', 'Eliminar todos os itens desta NF-e?')}/>
                                        <PettIf condicional={nfeItens.length > 0}>
                                            <span className="ms-auto me-2">
                                                {nfeItens.length} {nfeItens.length === 1 ? 'item' : 'itens'} · quantidade total <strong>{quantidadeTotal.toLocaleString('pt-BR', { maximumFractionDigits: 4 })}</strong>
                                            </span>
                                        </PettIf>
                                    </div>
                                </PettIf>
                                <PettIf condicional={visualizando && !nfeAberta}>
                                    <div className="d-flex flex-wrap gap-1">
                                        <span className="ms-2">{nfe.NFE_STATUS==="A" ? 'Esta NF-e já foi autorizada e não pode ser alterada.' : 'Esta NF-e não está em aberto.'}</span>
                                        <PettIf condicional={nfeItens.length > 0}>
                                            <span className="ms-auto me-2">
                                                {nfeItens.length} {nfeItens.length === 1 ? 'item' : 'itens'} · quantidade total <strong>{quantidadeTotal.toLocaleString('pt-BR', { maximumFractionDigits: 4 })}</strong>
                                            </span>
                                        </PettIf>
                                    </div>
                                </PettIf>
                                <PettIf condicional={operacao==="inserir" || operacao==="atualizar"}>
                                    <span className="ms-2">Salve ou Cancele as alterações antes de inserir/alterar itens</span>
                                </PettIf>
                            </div>
                            <PettIf condicional={visualizando && nfeAberta && itensDiSemAdicao > 0}>
                                <PettAlert variant="orange" className="mt-2">
                                    {itensDiSemAdicao === 1 ? '1 item tem' : itensDiSemAdicao + ' itens têm'} declaração de importação sem adição. Clique em "DI sem adição" para informar.
                                </PettAlert>
                            </PettIf>
                            <PettGrid className="mt-2" listagem={nfeItens} rowSelect={onRowSelectItem}>
                                <PettColumn field="NFI_CODIGO" header="Código"></PettColumn>
                                <PettColumn field="NFI_SEQUENCIA" header="Seq" align="right" alignHeader="right"></PettColumn>
                                <PettColumn field="NFI_PRODUTO" header="Produto" align="right" alignHeader="right"></PettColumn>
                                <PettColumn field="NFI_DESCRICAO" header="Descrição"></PettColumn>
                                <PettColumn field="ADICOES" header="DI" body={bodyDI} align="center" alignHeader="center"></PettColumn>
                                <PettColumn field="NFI_QUANTIDADE" header="Quantidade" align="right" alignHeader="right"></PettColumn>
                                <PettColumn field="NFI_VALORUNIT" header="Valor Unitário" body={(rowData) => formatarMoeda(rowData,'NFI_VALORUNIT')} align="right" alignHeader="right"></PettColumn>
                                <PettColumn field="NFI_VALORIPI" header="Valor IPI" body={(rowData) => formatarMoeda(rowData,'NFI_VALORIPI')} align="right" alignHeader="right"></PettColumn>
                                <PettColumn field="NFI_VALORTOTAL" header="Valor Total" body={(rowData) => formatarMoeda(rowData,'NFI_VALORTOTAL')} align="right" alignHeader="right"></PettColumn>
                                <PettColumn field="NFI_CFOP" header="CFOP" align="center" alignHeader="center"></PettColumn>
                                <PettColumn field="NFI_CLASSFISCAL" header="NCM" align="center" alignHeader="center"></PettColumn>
                                <PettColumn field="NFI_ALIQICMS" header="ICMS" align="right" alignHeader="right"></PettColumn>
                                <PettColumn field="NFI_ALIQIPI" header="IPI" align="right" alignHeader="right"></PettColumn>
                                {/* <PettColumn body={opcoesRegistro} header="Opções" exportable={false} style={{ minWidth: '4rem' }}></PettColumn> */}
                            </PettGrid>
                        </PettTabPanel>
                        <PettTabPanel header="Transportadora">
                            <div className="row mb-3 g-1">
                                <PettFieldDrop size="col-lg-2 col-md-4 col-sm-4" label="FRETE" name="NFE_FRETE" value={nfe.NFE_FRETE} set={setNfe} options={selectFrete} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldLoc size="col-lg-2 col-md-2 col-sm-12" label="TRANSPORTADORA" name="NFE_TRANSPORTADORA" value={nfe.NFE_TRANSPORTADORA} set={setNfe} onClick={() => setShowTransportadorasLoc(true)} onBlur={(e) => localizar(FORNECEDORES, e.target.value, setNfe, mapaTransportadoras)} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldText size="col-lg-4 col-md-4 col-sm-12" label="NOME TRANSPORTADORA" name="NFE_TRANSPNOME" value={nfe.NFE_TRANSPNOME} readOnly disabled/>
                                <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="CNPJ" name="NFE_TRANSPCNPJ" value={nfe.NFE_TRANSPCNPJ} readOnly disabled/>
                                <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="CPF" name="NFE_TRANSPCPF" value={nfe.NFE_TRANSPCPF} readOnly disabled/>
                                <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="INSCRIÇÃO ESTADUAL" name="NFE_TRANSPIE" value={nfe.NFE_TRANSPIE} readOnly disabled/>
                                <PettFieldText size="col-lg-4 col-md-6 col-sm-12" label="ENDEREÇO" name="NFE_TRANSPENDERECO" value={nfe.NFE_TRANSPENDERECO} readOnly disabled/>
                                <PettFieldText size="col-lg-3 col-md-4 col-sm-8" label="CIDADE" name="NFE_TRANSPCIDADE" value={nfe.NFE_TRANSPCIDADE} readOnly disabled/>
                                <PettFieldText size="col-lg-1 col-md-2 col-sm-4" label="UF" name="NFE_TRANSPESTADO" value={nfe.NFE_TRANSPESTADO} readOnly disabled/>
                                <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="FONE" name="NFE_TRANSPFONE" value={nfe.NFE_TRANSPFONE} readOnly disabled/>
                                <PettFieldText size="col-lg-4 col-md-6 col-sm-12" label="E-MAIL" name="NFE_TRANSPEMAIL" value={nfe.NFE_TRANSPEMAIL} readOnly disabled/>
                                <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="VOLUMES" name="NFE_VOLUMES" value={nfe.NFE_VOLUMES} set={setNfe} readOnly={disableFields} disabled={disableFields} keyfilter="int"/>
                                <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="NUMERAÇÃO VOLUMES" name="NFE_VOLUMESNUM" value={nfe.NFE_VOLUMESNUM} set={setNfe} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="ESPÉCIE" name="NFE_ESPECIE" value={nfe.NFE_ESPECIE} set={setNfe} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="MARCA" name="NFE_MARCA" value={nfe.NFE_MARCA} set={setNfe} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="LACRES" name="NFE_LACRES" value={nfe.NFE_LACRES} set={setNfe} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldFloat size="col-lg-2 col-md-3 col-sm-6" label="PESO BRUTO" name="NFE_PESOBRUTO" value={nfe.NFE_PESOBRUTO} set={setNfe} minDigits={3} maxDigits={3} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldFloat size="col-lg-2 col-md-3 col-sm-6" label="PESO LÍQUIDO" name="NFE_PESOLIQ" value={nfe.NFE_PESOLIQ} set={setNfe} minDigits={3} maxDigits={3} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="VEÍCULO PLACA" name="NFE_VEICULOPLACA" value={nfe.NFE_VEICULOPLACA} set={setNfe} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="VEÍCULO PLACA UF" name="NFE_VEICULOPLACAUF" value={nfe.NFE_VEICULOPLACAUF} set={setNfe} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="VEÍCULO RNTC" name="NFE_VEICULORNTC" value={nfe.NFE_VEICULORNTC} set={setNfe} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="REBOQUE PLACA" name="NFE_REBOQUEPLACA" value={nfe.NFE_REBOQUEPLACA} set={setNfe} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="REBOQUE PLACA UF" name="NFE_REBOQUEPLACAUF" value={nfe.NFE_REBOQUEPLACAUF} set={setNfe} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="REBOQUE RNTC" name="NFE_REBOQUERNTC" value={nfe.NFE_REBOQUERNTC} set={setNfe} readOnly={disableFields} disabled={disableFields}/>
                            </div>
                        </PettTabPanel>
                        <PettTabPanel header="Forma Pagamento">
                            <div className="row mb-3 g-1">
                                <PettFieldLoc size="col-lg-2 col-md-2 col-sm-12" label="CONDIÇÃO" name="NFE_CONDICAO" value={nfe.NFE_CONDICAO} set={setNfe} onClick={() => setShowCondicoesLoc(true)} onBlur={(e) => localizar(CONDICOES, e.target.value, setNfe, mapaCondicoes)} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldText size="col-lg-4 col-md-4 col-sm-12" label="DESCRIÇÃO CONDIÇÃO" name="CPG_DESCRICAO" value={nfe.CPG_DESCRICAO} readOnly disabled/>
                                <PettFieldText size="col-lg-6 col-md-6 col-sm-12" label="MEIO PAGAMENTO" name="CPG_MEIOPAGAMENTO" value={nfe.CPG_MEIOPAGAMENTO} readOnly disabled/>
                                <PettFieldDrop size="col-lg-6 col-md-6 col-sm-6" label="FORMA PAGAMENTO" name="NFE_FORMAPAGTO" value={nfe.NFE_FORMAPAGTO} set={setNfe} options={selectFormaPagamento} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldDrop size="col-lg-3 col-md-3 col-sm-6" label="DIA PREFERENCIAL" name="NFE_DIAPREFERENCIAL" value={nfe.NFE_DIAPREFERENCIAL} set={setNfe} options={selectDiaVencimento} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldDrop size="col-lg-6 col-md-6 col-sm-12" label="INTERMEDIADOR" name="NFE_INTERMEDIADOR" value={nfe.NFE_INTERMEDIADOR} set={setNfe} options={selectIntermediador} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldMask size="col-lg-3 col-md-3 col-sm-6" label="CNPJ INTERMEDIADOR" name="NFE_INTERMEDIADORCNPJ" value={nfe.NFE_INTERMEDIADORCNPJ} set={setNfe} mask="99.999.999/9999-99" readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldText size="col-lg-3 col-md-3 col-sm-6" label="CADASTRO NO INTERMEDIADOR" name="NFE_INTERMEDIADORCAD" value={nfe.NFE_INTERMEDIADORCAD} set={setNfe} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldTextArea size="col-lg-12 col-md-12 col-sm-12" label="SIMULAÇÃO" name="NFE_CONDICAOMEMO" value={nfe.NFE_CONDICAOMEMO} rows={10} autoResize readOnly disabled font="font-monospace"/>
                            </div>
                        </PettTabPanel>
                        <PettTabPanel header={referenciadas.length > 0 ? `Notas Referenciadas (${referenciadas.length})` : 'Notas Referenciadas'}>
                            <PettIf condicional={visualizando && exigeReferenciada && referenciadas.length === 0}>
                                <PettAlert variant="orange" className="mb-2">
                                    A finalidade {nfe.NFE_FINALIDADE} exige {finalidade === '2' ? 'a NF-e que está sendo complementada' : 'o documento da mercadoria devolvida'} como nota referenciada.
                                </PettAlert>
                            </PettIf>
                            <div className="box shadow-sm">
                                <PettIf condicional={visualizando && nfeAberta}>
                                    <div className="d-flex flex-wrap gap-1">
                                        <PettButton caption="Incluir" icone="plus" click={() => setReferenciadaModal({ linha: null })}/>
                                        <PettButton caption="Excluir Todas" icone="trash_can" click={excluirTodasReferenciadas} condicional={referenciadas.length > 0}/>
                                    </div>
                                </PettIf>
                                <PettIf condicional={visualizando && !nfeAberta}>
                                    <span className="ms-2">{nfe.NFE_STATUS==="A" ? 'Esta NF-e já foi autorizada e não pode ser alterada.' : 'Esta NF-e não está em aberto.'}</span>
                                </PettIf>
                                <PettIf condicional={operacao==="inserir" || operacao==="atualizar"}>
                                    <span className="ms-2">Salve ou Cancele as alterações antes de incluir/alterar notas referenciadas</span>
                                </PettIf>
                            </div>
                            <PettGrid className="mt-2" listagem={referenciadas} rowSelect={(linha) => { if (visualizando) setReferenciadaModal({ linha }); }}
                                emptyMessage="Nenhuma nota referenciada. Use nas devoluções, nas notas complementares e de ajuste, e para citar o cupom fiscal ou o CT-e da operação.">
                                <PettColumn field="NFR_TIPO" header="Tipo" body={(r) => <PettBadge variant="neutral" contador={false}>{rotuloTipoReferenciada(r.NFR_TIPO)}</PettBadge>}></PettColumn>
                                <PettColumn header="Documento" body={(r) => resumoReferenciada(r)}></PettColumn>
                                <PettColumn header="Chave de Acesso / Emitente" body={(r) => r.NFR_CHAVEACESSO
                                    ? <span style={{ fontFamily: 'monospace', fontSize: '.85em' }}>{formatarChave(r.NFR_CHAVEACESSO)}</span>
                                    : (r.NFR_CNPJEMITENTE || r.NFR_CPFEMITENTE || '')}></PettColumn>
                            </PettGrid>
                        </PettTabPanel>
                        <PettTabPanel header="Totais">
                            <div className="row mb-3 g-1">
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="TOTAL PRODUTOS" name="NFE_TOTALPRODUTOS" value={nfe.NFE_TOTALPRODUTOS} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="TOTAL SERVIÇOS" name="NFE_TOTALSERVICOS" value={nfe.NFE_TOTALSERVICOS} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="TOTAL ITENS" name="NFE_TOTALITENS" value={nfe.NFE_TOTALITENS} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="TOTAL BRUTO" name="NFE_TOTALBRUTO" value={nfe.NFE_TOTALBRUTO} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="VALOR FRETE" name="NFE_VALORFRETE" value={nfe.NFE_VALORFRETE} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="VALOR SEGURO" name="NFE_VALORSEGURO" value={nfe.NFE_VALORSEGURO} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="VALOR DESP. ACESSÓRIAS" name="NFE_VALORDESPACES" value={nfe.NFE_VALORDESPACES} readOnly disabled/>
                                <PettFieldText size="col-lg-2 col-md-6 col-sm-6" label="% DESCONTO" name="NFE_DESCPORC" value={nfe.NFE_DESCPORC} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="VALOR DESCONTO" name="NFE_DESCVALOR" value={nfe.NFE_DESCVALOR} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="VALOR TOTAL" name="NFE_VALORTOTAL" value={nfe.NFE_VALORTOTAL} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="CUSTO TOTAL" name="NFE_CUSTOTOTAL" value={nfe.NFE_CUSTOTOTAL} readOnly disabled/>
                                <PettFieldText size="col-lg-2 col-md-6 col-sm-6" label="% LUCRO" name="NFE_LUCROPORC" value={nfe.NFE_LUCROPORC} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="VALOR LUCRO" name="NFE_LUCROVALOR" value={nfe.NFE_LUCROVALOR} readOnly disabled/>
                            </div>

                            <strong>Totais IRRF</strong>
                            <div className="row mb-3 g-1 pt-1">
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="BASE CALC." name="NFE_BASEIRRF" value={nfe.NFE_BASEIRRF} set={setNfe} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="TOTAL" name="NFE_TOTALIRRF" value={nfe.NFE_TOTALIRRF} set={setNfe} readOnly={disableFields} disabled={disableFields}/>
                            </div>

                            <strong>Totais Comissão</strong>
                            <div className="row mb-3 g-1 pt-1">
                                <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="% COMISSÃO" name="NFE_COMISSAO" value={nfe.NFE_COMISSAO} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-3 col-sm-6" label="TOTAL COMISSÃO" name="NFE_TOTALCOMISSAO" value={nfe.NFE_TOTALCOMISSAO} readOnly disabled/>
                                <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="% COMISSÃO REP." name="NFE_COMISSAOREP" value={nfe.NFE_COMISSAOREP} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-3 col-sm-6" label="TOTAL COMISSÃO REP." name="NFE_TOTALCOMISSAOREP" value={nfe.NFE_TOTALCOMISSAOREP} readOnly disabled/>
                            </div>

                            <strong>Totais ICMS</strong>
                            <div className="row mb-3 g-1 pt-1">
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="BASE CALC." name="NFE_BASEICMS" value={nfe.NFE_BASEICMS} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="TOTAL" name="NFE_TOTALICMS" value={nfe.NFE_TOTALICMS} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="BASE CALC. ST" name="NFE_BASEICMSST" value={nfe.NFE_BASEICMSST} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="TOTAL ST" name="NFE_TOTALICMSST" value={nfe.NFE_TOTALICMSST} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="TOTAL UF DEST" name="NFE_TOTALICMSUFDEST" value={nfe.NFE_TOTALICMSUFDEST} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="TOTAL UF REMET" name="NFE_TOTALICMSUFREMET" value={nfe.NFE_TOTALICMSUFREMET} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="TOTAL FCP" name="NFE_TOTALFCP" value={nfe.NFE_TOTALFCP} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="TOTAL FCP ST" name="NFE_TOTALFCPST" value={nfe.NFE_TOTALFCPST} readOnly disabled/>
                            </div>

                            <strong>Totais PIS</strong>
                            <div className="row mb-3 g-1 pt-1">
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="BASE CALC." name="NFE_BASEPIS" value={nfe.NFE_BASEPIS} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="TOTAL" name="NFE_TOTALPIS" value={nfe.NFE_TOTALPIS} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="BASE CALC. ST" name="NFE_BASEPISST" value={nfe.NFE_BASEPISST} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="TOTAL ST" name="NFE_TOTALPISST" value={nfe.NFE_TOTALPISST} readOnly disabled/>
                            </div>

                            <strong>Totais COFINS</strong>
                            <div className="row mb-3 g-1 pt-1">
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="BASE CALC." name="NFE_BASECOFINS" value={nfe.NFE_BASECOFINS} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="TOTAL" name="NFE_TOTALCOFINS" value={nfe.NFE_TOTALCOFINS} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="BASE CALC. ST" name="NFE_BASECOFINSST" value={nfe.NFE_BASECOFINSST} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="TOTAL ST" name="NFE_TOTALCOFINSST" value={nfe.NFE_TOTALCOFINSST} readOnly disabled/>
                            </div>

                            <strong>Totais ISS</strong>
                            <div className="row mb-3 g-1 pt-1">
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="BASE CALC." name="NFE_BASEISS" value={nfe.NFE_BASEISS} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="TOTAL" name="NFE_TOTALISS" value={nfe.NFE_TOTALISS} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="DEDUÇÃO" name="NFE_TOTALISSDEDUCAO" value={nfe.NFE_TOTALISSDEDUCAO} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="DESC. COND." name="NFE_TOTALISSDESCCOND" value={nfe.NFE_TOTALISSDESCCOND} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="DESC. INCOND." name="NFE_TOTALISSDESCINCOND" value={nfe.NFE_TOTALISSDESCINCOND} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="OUTROS" name="NFE_TOTALISSOUTROS" value={nfe.NFE_TOTALISSOUTROS} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="RETENÇÃO" name="NFE_TOTALISSRETENCAO" value={nfe.NFE_TOTALISSRETENCAO} readOnly disabled/>
                                <PettFieldDate size="col-lg-2 col-md-6 col-sm-6" label="DATA PREST. SERV." name="NFE_DTPRESTSERVICO" value={nfe.NFE_DTPRESTSERVICO} set={setNfe} readOnly={disableFields} disabled={disableFields}/>
                            </div>

                            <strong>Totais IPI</strong>
                            <div className="row mb-3 g-1 pt-1">
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="BASE CALC." name="NFE_BASEIPI" value={nfe.NFE_BASEIPI} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="TOTAL" name="NFE_TOTALIPI" value={nfe.NFE_TOTALIPI} readOnly disabled/>
                            </div>

                            <strong>Totais II</strong>
                            <div className="row mb-3 g-1 pt-1">
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="BASE CALC." name="NFE_BASEII" value={nfe.NFE_BASEII} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="TOTAL" name="NFE_TOTALII" value={nfe.NFE_TOTALII} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="TOTAL ADUANA" name="NFE_TOTALADUANA" value={nfe.NFE_TOTALADUANA} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="TOTAL IOF" name="NFE_TOTALIOF" value={nfe.NFE_TOTALIOF} readOnly disabled/>
                            </div>

                            <strong>Totais Simples Nacional</strong>
                            <div className="row mb-3 g-1 pt-1">
                                <PettFieldText size="col-lg-2 col-md-6 col-sm-6" label="% CRÉDITO" name="NFE_ALIQICMSCREDSN" value={nfe.NFE_ALIQICMSCREDSN} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="TOTAL" name="NFE_TOTALICMSCREDSN" value={nfe.NFE_TOTALICMSCREDSN} readOnly disabled/>
                            </div>

                            <strong>Totais Tributos</strong>
                            <div className="row mb-3 g-1 pt-1">
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="FEDERAL" name="NFE_TOTALTRIBUTOSFED" value={nfe.NFE_TOTALTRIBUTOSFED} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="ESTADUAL" name="NFE_TOTALTRIBUTOSEST" value={nfe.NFE_TOTALTRIBUTOSEST} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="MUNICIPAL" name="NFE_TOTALTRIBUTOSMUN" value={nfe.NFE_TOTALTRIBUTOSMUN} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="IMPORTAÇÃO" name="NFE_TOTALTRIBUTOSIMP" value={nfe.NFE_TOTALTRIBUTOSIMP} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="TOTAL" name="NFE_TOTALTRIBUTOS" value={nfe.NFE_TOTALTRIBUTOS} readOnly disabled/>
                            </div>
                        </PettTabPanel>
                        <PettTabPanel header="Reforma Tributária">
                            <strong>Ente Governamental</strong>
                            <div className="row mb-3 g-1 pt-1">
                                <PettFieldDrop size="col-lg-3 col-md-4 col-sm-6" label="TIPO ENTE GOVERNAMENTAL" name="NFE_GOVERNAMENTAL" value={nfe.NFE_GOVERNAMENTAL} set={setNfe} options={selectGovernamental} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldDrop size="col-lg-3 col-md-4 col-sm-6" label="TIPO OPERAÇÃO GOVERNAMENTAL" name="NFE_GOVERNAMENTALOP" value={nfe.NFE_GOVERNAMENTALOP} set={setNfe} options={selectGovernamentalOp} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldFloat size="col-lg-2 col-md-4 col-sm-6" label="% REDUTOR" name="NFE_GOVERNAMENTALALIQRED" value={nfe.NFE_GOVERNAMENTALALIQRED} set={setNfe} minDigits={2} maxDigits={4} readOnly={disableFields} disabled={disableFields}/>
                            </div>

                            <strong>Nota de Débito/Crédito</strong>
                            <div className="row mb-3 g-1 pt-1">
                                <PettFieldDrop size="col-lg-6 col-md-6 col-sm-12" label="TIPO NF DÉBITO" name="NFE_NOTADEBITO" value={nfe.NFE_NOTADEBITO} set={setNfe} options={selectNotaDebito} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldDrop size="col-lg-6 col-md-6 col-sm-12" label="TIPO NF CRÉDITO" name="NFE_NOTACREDITO" value={nfe.NFE_NOTACREDITO} set={setNfe} options={selectNotaCredito} readOnly={disableFields} disabled={disableFields}/>
                            </div>

                            <strong>Totais IBS/CBS/IS</strong>
                            <div className="row mb-3 g-1 pt-1">
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="BASE IBS/CBS" name="NFE_BASEIBSCBS" value={nfe.NFE_BASEIBSCBS} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="BASE IS" name="NFE_BASEIS" value={nfe.NFE_BASEIS} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="TOTAL IS" name="NFE_TOTALIS" value={nfe.NFE_TOTALIS} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="TOTAL NF (RTC)" name="NFE_VALORTOTALRTC" value={nfe.NFE_VALORTOTALRTC} readOnly disabled/>
                            </div>

                            <strong>CBS</strong>
                            <div className="row mb-3 g-1 pt-1">
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="CRÉD. PRESUMIDO" name="NFE_CBSCREDPRES" value={nfe.NFE_CBSCREDPRES} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="CRÉD. PRESUMIDO SUSP." name="NFE_CBSCREDPRESSUS" value={nfe.NFE_CBSCREDPRESSUS} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="DEVOLUÇÃO" name="NFE_CBSDEVOLUCAO" value={nfe.NFE_CBSDEVOLUCAO} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="DIFERIMENTO" name="NFE_CBSDIFERIMENTO" value={nfe.NFE_CBSDIFERIMENTO} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="MONOFÁSICO" name="NFE_CBSMONO" value={nfe.NFE_CBSMONO} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="MONOFÁSICO RETENÇÃO" name="NFE_CBSMONORETENCAO" value={nfe.NFE_CBSMONORETENCAO} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="MONOFÁSICO RETIDO" name="NFE_CBSMONORETIDO" value={nfe.NFE_CBSMONORETIDO} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="TOTAL CBS" name="NFE_CBSVALOR" value={nfe.NFE_CBSVALOR} readOnly disabled/>
                            </div>

                            <strong>IBS</strong>
                            <div className="row mb-3 g-1 pt-1">
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="CRÉD. PRESUMIDO" name="NFE_IBSCREDPRES" value={nfe.NFE_IBSCREDPRES} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="CRÉD. PRESUMIDO SUSP." name="NFE_IBSCREDPRESSUS" value={nfe.NFE_IBSCREDPRESSUS} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="MUN. DEVOLUÇÃO" name="NFE_IBSMUNDEVOLUCAO" value={nfe.NFE_IBSMUNDEVOLUCAO} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="MUN. DIFERIMENTO" name="NFE_IBSMUNDIFERIMENTO" value={nfe.NFE_IBSMUNDIFERIMENTO} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="MUN. VALOR" name="NFE_IBSMUNVALOR" value={nfe.NFE_IBSMUNVALOR} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="EST. DEVOLUÇÃO" name="NFE_IBSUFDEVOLUCAO" value={nfe.NFE_IBSUFDEVOLUCAO} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="EST. DIFERIMENTO" name="NFE_IBSUFDIFERIMENTO" value={nfe.NFE_IBSUFDIFERIMENTO} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="EST. VALOR" name="NFE_IBSUFVALOR" value={nfe.NFE_IBSUFVALOR} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="MONOFÁSICO" name="NFE_IBSMONO" value={nfe.NFE_IBSMONO} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="MONOFÁSICO RETENÇÃO" name="NFE_IBSMONORETENCAO" value={nfe.NFE_IBSMONORETENCAO} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="MONOFÁSICO RETIDO" name="NFE_IBSMONORETIDO" value={nfe.NFE_IBSMONORETIDO} readOnly disabled/>
                                <PettFieldMoney size="col-lg-2 col-md-6 col-sm-6" label="TOTAL IBS" name="NFE_IBSVALOR" value={nfe.NFE_IBSVALOR} readOnly disabled/>
                            </div>
                        </PettTabPanel>
                        <PettTabPanel header="Exportação">
                            <div className="row mb-3 g-1">
                                <PettFieldText size="col-lg-2 col-md-3 col-sm-4" label="UF DE SAÍDA" name="NFE_EXUFSAIDA" value={nfe.NFE_EXUFSAIDA} set={setNfe} length="2" readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldText size="col-lg-6 col-md-9 col-sm-8" label="LOCAL DE EMBARQUE" name="NFE_EXLOCAL" value={nfe.NFE_EXLOCAL} set={setNfe} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldText size="col-lg-4 col-md-6 col-sm-12" label="ID ESTRANGEIRO (DO CLIENTE)" name="NFE_IDESTRANGEIRO" value={nfe.NFE_IDESTRANGEIRO} readOnly disabled/>
                            </div>
                        </PettTabPanel>
                        <PettTabPanel header="Outros">
                            <strong>Geral</strong>
                            <div className="row mb-3 g-1 pt-1">
                                <PettFieldText size="col-lg-2 col-md-6 col-sm-6" label="CHAVE DE ACESSO" name="NFE_CHAVEACESSO" value={nfe.NFE_CHAVEACESSO} readOnly disabled/>
                                {/* <PettFieldText size="col-lg-2 col-md-6 col-sm-6" label="PEDIDO DE VENDA" name="NFE_VENDA" value={nfe.NFE_VENDA} readOnly disabled/> */}
                                {/* <PettFieldText size="col-lg-2 col-md-6 col-sm-6" label="TABELA DE PREÇO" name="NFE_TABELAPRECO" value={nfe.NFE_TABELAPRECO} readOnly disabled/> */}
                                {/* <PettFieldText size="col-lg-2 col-md-6 col-sm-6" label="CARTAS DE CORREÇÃO" name="NFE_TOTALCCE" value={nfe.NFE_TOTALCCE} readOnly disabled/> */}
                                {/* <PettFieldText size="col-lg-2 col-md-6 col-sm-6" label="LOTE" name="NFE_LOTE" value={nfe.NFE_LOTE} readOnly disabled/> */}
                                <PettFieldText size="col-lg-2 col-md-6 col-sm-6" label="MODELO" name="NFE_MODELO" value={nfe.NFE_MODELO} set={setNfe} readOnly={disableFields} disabled={disableFields} keyfilter="int"/>
                                <PettFieldText size="col-lg-2 col-md-6 col-sm-6" label="SERIE" name="NFE_SERIE" value={nfe.NFE_SERIE} set={setNfe} readOnly={disableFields} disabled={disableFields} keyfilter="int"/>
                                <PettFieldText size="col-lg-2 col-md-6 col-sm-6" label="CONSULTADA" name="NFE_CONSULTADA" value={nfe.NFE_CONSULTADA} readOnly disabled/>
                            </div>

                            <strong>Autorização</strong>
                            <div className="row mb-3 g-1 pt-1">
                                <PettFieldText size="col-lg-2 col-md-6 col-sm-6" label="PROTOCOLO AUTORIZAÇÃO" name="NFE_PROTOCOLO" value={nfe.NFE_PROTOCOLO} readOnly disabled/>
                                <PettFieldText size="col-lg-2 col-md-6 col-sm-6" label="DATA HORA AUTORIZAÇÃO" name="NFE_PROTOCOLODH" value={nfe.NFE_PROTOCOLODH} readOnly disabled/>
                                <PettFieldText size="col-lg-2 col-md-6 col-sm-6" label="RECIBO DE ENVIO" name="NFE_RECIBO" value={nfe.NFE_RECIBO} readOnly disabled/>
                                <PettFieldText size="col-lg-2 col-md-6 col-sm-6" label="DATA HORA RECIBO" name="NFE_RECIBODH" value={nfe.NFE_RECIBODH} readOnly disabled/>
                            </div>
                            
                            <strong>Cancelamento</strong>
                            <div className="row mb-3 g-1 pt-1">
                                <PettFieldText size="col-lg-2 col-md-6 col-sm-6" label="MOTIVO CANCELAMENTO" name="NFE_MOTIVOCANCELAMENTO" value={nfe.NFE_MOTIVOCANCELAMENTO} readOnly disabled/>
                                <PettFieldText size="col-lg-2 col-md-6 col-sm-6" label="PROTOCOLO CANCELAMENTO" name="NFE_PROTOCOLOCANC" value={nfe.NFE_PROTOCOLOCANC} readOnly disabled/>
                                <PettFieldText size="col-lg-2 col-md-6 col-sm-6" label="DATA HORA CANCELAMENTO" name="NFE_PROTOCOLOCANCDH" value={nfe.NFE_PROTOCOLOCANCDH} readOnly disabled/>
                            </div>
    
                            <strong>Inutilização</strong>
                            <div className="row mb-3 g-1 pt-1">
                                <PettFieldText size="col-lg-2 col-md-6 col-sm-6" label="MOTIVO INUTILIZAÇÃO" name="NFE_MOTIVOINUTILIZACAO" value={nfe.NFE_MOTIVOINUTILIZACAO} readOnly disabled/>
                                <PettFieldText size="col-lg-2 col-md-6 col-sm-6" label="PROTOCOLO INUTILIZAÇÃO" name="NFE_PROTOCOLOINUT" value={nfe.NFE_PROTOCOLOINUT} readOnly disabled/>
                                <PettFieldText size="col-lg-2 col-md-6 col-sm-6" label="DATA HORA INUTILIZAÇÃO" name="NFE_PROTOCOLOINUTDH" value={nfe.NFE_PROTOCOLOINUTDH} readOnly disabled/>
                            </div>
                        </PettTabPanel>
                    </PettTab>
                </PettIf>
            </ColunaCentral>
            <div className="mb-5"></div>
        </PettIf>

        <PettIf condicional={operacao==="listar" || operacao===""}>
            <ColunaCentral left="false" right="false" className="container-fluid pt-3">
                <div className="row mb-2 gx-1 ">
                    <PettFieldText size="col-xl-1 col-lg-2 col-md-3 col-sm-4 mb-1" label="CÓDIGO" name="NFE_CODIGO" value={pesquisa.NFE_CODIGO} set={setPesquisa} keyfilter="int"/>
                    <PettFieldDate size="col-xl-1 col-lg-2 col-md-3 col-sm-4 mb-1" label="DATA INICIAL" name="datainicial" value={pesquisa.datainicial} set={setPesquisa}/>
                    <PettFieldDate size="col-xl-1 col-lg-2 col-md-3 col-sm-4 mb-1" label="DATA FINAL" name="datafinal" value={pesquisa.datafinal} set={setPesquisa}/>
                    <PettFieldDrop size="col-xl-2 col-lg-2 col-md-3 col-sm-4 mb-1" label="STATUS" name="NFE_STATUS" value={pesquisa.NFE_STATUS} options={selectStatusVendas} set={setPesquisa}/>
                    <PettFieldText size="col-xl-2 col-lg-2 col-md-2 col-sm-3 mb-1" label="CÓDIGO CLIENTE" name="NFE_CLIENTE" value={pesquisa.NFE_CLIENTE} set={setPesquisa} />
                    <PettFieldText size="col-xl-3 col-lg-4 col-md-6 col-sm-5 mb-1" label="CLIENTE" name="NFE_NOME" value={pesquisa.NFE_NOME} set={setPesquisa} />
                    <PettFieldText size="col-xl-2 col-lg-3 col-md-4 col-sm-4 mb-1" label="PEDIDO CLIENTE" name="NFE_PEDIDOCLIENTE" value={pesquisa.NFE_PEDIDOCLIENTE} set={setPesquisa} />
                </div>

                <div className="box shadow-sm">
                    <PettButton caption="Pesquisar" icone="search" click={pesquisar} />
                    <PettButton caption="Limpar" icone="reset" click={reset} />
                </div>

                <PettGrid className="mt-4" listagem={listagem} rowSelect={onRowSelect}>
                    <PettColumn field="NFE_CODIGO" header="Código" sortable ></PettColumn>
                    <PettColumn field="NFE_NFE" header="Cód. NFe" sortable ></PettColumn>
                    <PettColumn field="NFE_CLIENTE" header="Cliente" sortable ></PettColumn>
                    <PettColumn field="NFE_NOME" header="Nome Cliente" sortable></PettColumn>
                    <PettColumn field="NFE_STATUS" body={bodyStatus} header="Status" align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="NFE_DTEMISSAO" header="Emissão" body={(rowData) => formatarDataStr2(rowData,'NFE_DTEMISSAO')} sortable ></PettColumn>
                    <PettColumn field="NFE_VALORTOTAL" header="Valor Total" body={(rowData) => formatarMoeda(rowData,'NFE_VALORTOTAL')} align="right" alignHeader="right"></PettColumn>
                    <PettColumn field="NFE_VENDEDOR" header="Vendedor" align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="VEN_NOME" header="Nome Vendedor"></PettColumn>
                    <PettColumn field="NFE_PEDIDOCLIENTE" header="N. Ped. Cliente" align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="NFE_VIAINTERNET" header="Via Internet" align="center" alignHeader="center"></PettColumn>
                    {/* <PettColumn body={opcoesRegistro} header="Opções" exportable={false} style={{ minWidth: '4rem' }}></PettColumn> */}
                </PettGrid>
                <Sentinela onIntersect={carregarMais} carregando={carregando} final={final} length={listagem.length} erro={erro}/>
            </ColunaCentral>
        </PettIf>           
    
        <Rodape />
        <ClientesLoc showModal={showClientesLoc} onCloseModal={(data) => { selecionar(data, setNfe, mapaClientes); setShowClientesLoc(false); }}/>
        <CondicoesLoc showModal={showCondicoesLoc} onCloseModal={(data) => { selecionar(data, setNfe, mapaCondicoes); setShowCondicoesLoc(false); }}/>
        <FornecedoresLoc showModal={showTransportadorasLoc} onCloseModal={(data) => { selecionar(data, setNfe, mapaTransportadoras); setShowTransportadorasLoc(false); }}/>
        <NaturezasLoc showModal={showNaturezasLoc} onCloseModal={(data) => { selecionar(data, setNfe, mapaNaturezas); setShowNaturezasLoc(false); }}/>
        <VendedoresLoc showModal={showVendedoresLoc} onCloseModal={(data) => { selecionar(data, setNfe, mapaVendedores); setShowVendedoresLoc(false); }}/>
        <VendedoresLoc showModal={showExpedidoresLoc} onCloseModal={(data) => { selecionar(data, setNfe, mapaExpedidores); setShowExpedidoresLoc(false); }}/>
        <VendedoresLoc showModal={showRepresentantesLoc} onCloseModal={(data) => { selecionar(data, setNfe, mapaRepresentantes); setShowRepresentantesLoc(false); }}/>
        <NfesItens showModal={showItem} onCloseModal={itemClose} nfe={nfe} item={nfeItem} operacao={operacaoItem} aba={abaItem} onAdicoesAlteradas={adicoesAlteradas}/>
        <PettIf condicional={showGerarBoletos}>
            <NfesGerarBoletos showModal={showGerarBoletos} nfe={nfe} onCloseModal={() => setShowGerarBoletos(false)}/>
        </PettIf>
        <NfesReferenciadas showModal={!!referenciadaModal} nfe={nfe} referenciada={referenciadaModal?.linha ?? null} editavel={visualizando && nfeAberta}
            onCloseModal={referenciadasClose}/>
        <PettIf condicional={showRelatorios}>
            <NfesRel showModal={showRelatorios} onCloseModal={() => setShowRelatorios(false)}/>
        </PettIf>
        <PettIf condicional={movimentos!==''}>
            <NfesMovimentos showModal={movimentos!==''} onCloseModal={() => setMovimentos('')} nfe={nfe} tipo={movimentos}/>
        </PettIf>
        <PettIf condicional={showArquivos}>
            <NfesArquivos showModal={showArquivos} onCloseModal={() => setShowArquivos(false)} nfe={nfe}/>
        </PettIf>
        <PettIf condicional={showZipar}>
            <ZiparDFE showModal={showZipar} onCloseModal={() => setShowZipar(false)} endpoint="firenet/nfes" tipo="NFE"/>
        </PettIf>
        <PettIf condicional={showCCe}>
            <NfesCCe showModal={showCCe} nfe={nfe} onCloseModal={(alterou) => { setShowCCe(false); if (alterou) getRegistro(nfe.NFE_CODIGO); }}/>
        </PettIf>
        <PettIf condicional={showAtualizarItens}>
            <AtualizarItens showModal={showAtualizarItens} endpoint="firenet/nfes" chave={{ NFE_CODIGO: nfe.NFE_CODIGO }} itens={nfeItens} prefixo="NFI_"
                onCloseModal={(dados) => { setShowAtualizarItens(false); if (dados) getRegistro(nfe.NFE_CODIGO); }}/>
        </PettIf>
        <PettIf condicional={!!envioWhatsApp}>
            <WhatsAppEnviar showModal={!!envioWhatsApp} titulo={'Enviar a NF-e ' + nfe.NFE_CODIGO + ' por WhatsApp'} cliente={envioWhatsApp?.NFE_CLIENTE}
                mensagem={envioWhatsApp?.MENSAGEM} op="enviarnfe" dados={{ NFE_CODIGO: nfe.NFE_CODIGO }}
                onCloseModal={() => setEnvioWhatsApp(null)}/>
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

        <PettModal show={!!protocolo} title={'Protocolo de autorização da NF-e ' + nfe.NFE_CODIGO} fechar={false} size="md">
            <div className="row g-1">
                <PettFieldText size="col-6" label="PROTOCOLO" name="PROTOCOLO" value={protocolo?.PROTOCOLO ?? ''} set={setProtocolo} keyfilter="int" length="20"/>
                <PettFieldMask size="col-6" label="DATA E HORA (COM FUSO)" name="DATAHORA" value={protocolo?.DATAHORA ?? ''} set={setProtocolo} mask="99/99/9999 99:99:99-99:99"/>
            </div>
            <div className="small mt-2">Use quando a NF-e foi autorizada e o retorno não chegou. Ex.: 03/12/2026 14:35:20-03:00.</div>
            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-end gap-1">
                    <PettButton caption="Gravar" icone="checkmark" click={gravarProtocolo}/>
                    <PettButton caption="Cancelar" icone="cancel" click={() => setProtocolo(null)}/>
                </div>
            </PettModal.Footer>
        </PettModal>

        <PettModal show={!!justificativa} title={(justificativa?.op==='inutilizar' ? 'Inutilizar a NF-e ' : 'Cancelar a NF-e ') + nfe.NFE_CODIGO} fechar={false} size="md">
            <div className="row g-1">
                <PettFieldTextArea size="col-12" label="JUSTIFICATIVA (MÍNIMO 15 CARACTERES)" name="TEXTO" value={justificativa?.TEXTO ?? ''} set={setJustificativa} rows={3} maxLength={120}/>
            </div>
            <div className="small mt-2">
                {justificativa?.op==='inutilizar'
                    ? 'O número da NF-e será inutilizado na SEFAZ. Depois disso, a nota não pode mais ser emitida nem alterada, e o pedido de venda dela fica inutilizado.'
                    : 'O cancelamento é registrado na SEFAZ e, em seguida, o estoque é estornado, as contas a receber em aberto são canceladas e o pedido de venda é cancelado. As contas já baixadas aparecem no resultado, para o estorno manual.'}
            </div>
            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-end gap-1">
                    <PettButton caption={justificativa?.op==='inutilizar' ? 'Inutilizar' : 'Cancelar NF-e'} icone="checkmark" click={confirmarJustificativa}/>
                    <PettButton caption="Voltar" icone="cancel" click={() => setJustificativa(null)}/>
                </div>
            </PettModal.Footer>
        </PettModal>
    </>
}

export default Nfes;