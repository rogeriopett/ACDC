//Atualizacoes:
//2026.12.03 - Refeito a partir do NfesItens (useTabela, chave NFE_CODIGO + NFI_CODIGO): abas IBS/CBS e IS da reforma tributaria, regra
//             fiscal do produto ao trocar o produto e "Aplicar outra regra fiscal" (op regrafiscal do Phill, como no FormNfeItens do
//             Firenet). Corrigidos os campos com nome errado, que nao eram gravados (ICMS ST retido, deducao e retencao do ISS,
//             incentivo fiscal, AFRMM), o onBlur do CFOP (chamava funcao inexistente), o LOTE (abria o localizador de cidades) e o
//             % de reducao do ICMS (estava repetido como ALIQ. ICMS ST). Novo: PROCESSO do ISS.
//2026.12.04 - Itens so editaveis com a NF-e em aberto e sem protocolo de autorizacao (nfeAberta); antes a nota autorizada deixava editar.
//2026.12.07 - Valor unitario do produto pela tabela de preco da capa (NFE_TABELAPRECO, que vem do cliente: V = preco de venda, 1 a 6 = tabelas).
//2026.12.09 - Aba Importacao com as adicoes da DI (FormNfeItensAdicoes do Firenet, que ficava no botao direito da grade): grade +
//             formulario (ops adicoes, adicaoinserir, adicaoatualizar e adicaoexcluir), contador na aba e avisos de DI sem adicao.
//             Prop aba (aba inicial; ABA_IMPORTACAO abre direto nas adicoes) e onAdicoesAlteradas(NFI_CODIGO, quantidade).
//2026.12.09 - Avisos no PettAlert do pacote (antes div com as classes alert do Bootstrap).
//2026.12.09 - Topo do modal em secoes (Produto, Quantidade e valores, Fiscal e pedido do cliente) com as linhas completas; codigo e
//             nota saem dos campos e vao para o titulo ("Item n da NF-e x" / "Incluir item na NF-e x"); valor total em negrito.
//2026.12.09 - Topo em duas colunas: a esquerda os blocos Produto e Fiscal e pedido do cliente, a direita o bloco Quantidade e valores
//             (dois campos por linha) com o valor total do item no fim; no celular os blocos ficam um embaixo do outro.
//2026.12.09 - Escolher o produto nao apaga mais o almoxarifado: o mapa copiava o PRO_ALMOXARIFADO, que nao existe (como no Firenet, o
//             item fica com o almoxarifado que ja tinha). Item novo com o almoxarifado padrao (PAR_ALMOXARIFADOPADRAO e descricao, op
//             parametros), no lugar do '1' fixo.
//2026.12.09 - Item novo com quantidade 1,000 (o padrao era o texto '1', que o PettFieldFloat mostrava como 0,001).
import { useContext, useEffect, useRef, useState } from 'react';

import { PettAlert } from 'pett-componentes';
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
import { useLocalizar, ALMOXARIFADOS, CIDADES, CLASSFISCAL, ICMS, IPI, ISS, NATUREZAS, PAISES, PISCOFINS, PRODUTOS  } from '../../Hooks/useLocalizar';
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
import { selectOrigem, selectDesoneracao, selectIndicadorIss, selectIntermedio, selectModalidade, selectModalidadeST, selectSimNao, selectViaTransporte } from '../../Combox';
import { formatarMoeda, tratarCatch } from '../../Funcoes';
import './ItensModal.css';

// indice da aba Importacao no PettTab do item (ICMS, IPI, PIS, COFINS, ISS, IBS/CBS, IS, Importacao...).
export const ABA_IMPORTACAO = 7;
const adicaoVazia = { NFA_CODIGO: '', NFA_NUMERO: '', NFA_SEQUENCIA: '', NFA_FABRICANTE: '', NFA_DESCONTODI: '0', NFA_DRAWBACK: '' };

const mapaAlmoxarifados = { NFI_ALMOXARIFADO: 'ALM_CODIGO', ALM_DESCRICAO: 'ALM_DESCRICAO' };
const mapaBeneficios    = { NFI_BENEFICIO: 'BEN_CODIGO' };
const mapaCidades       = { NFI_CIDADEISS: 'CID_CODIGO' };
const mapaClassFiscal   = { NFI_CLASSFISCAL: 'CLF_CODIGO', CLF_DESCRICAO: 'CLF_DESCRICAO', NFI_EXCECAO: 'CLF_EXCECAO' };
const mapaIcms          = { NFI_CSTICMS: 'ICM_CODIGO', ICM_DESCRICAO: 'ICM_DESCRICAO' };
const mapaIpi           = { NFI_CSTIPI: 'IPI_CODIGO', IPI_DESCRICAO: 'IPI_DESCRICAO' };
const mapaIss           = { NFI_TIPOISS: 'ISS_CODIGO', ISS_DESCRICAO: 'ISS_DESCRICAO' };
const mapaNaturezas     = { NFI_CFOP: 'NAT_CODIGO', NAT_DESCRICAO: 'NAT_DESCRICAO' };
const mapaPaises        = { NFI_PAISISS: 'PAI_CODIGO' };
const mapaPis           = { NFI_CSTPIS: 'PIS_CODIGO', PIS_DESCRICAO: 'PIS_DESCRICAO' };
const mapaCofins        = { NFI_CSTCOFINS: 'PIS_CODIGO', PIS_DESCRICAO1: 'PIS_DESCRICAO' };
const mapaProdutos      = { 
    NFI_ALIQCOFINS: 'PRO_ALIQCOFINS',
    NFI_ALIQCOFINSST: 'PRO_ALIQCOFINSST',
    NFI_ALIQFCP: 'PRO_ALIQFCP',
    NFI_ALIQFCPST: 'PRO_ALIQFCPST',
    NFI_ALIQICMS: 'PRO_ALIQICMS',
    NFI_ALIQICMSADICST: 'PRO_ALIQICMSADICST',
    NFI_ALIQICMSRED: 'PRO_ALIQICMSRED',
    NFI_ALIQICMSST: 'PRO_ALIQICMSST',
    NFI_ALIQICMSINTER: 'PRO_ALIQICMSINTER',
    NFI_ALIQICMSINTERPART: 'PRO_ALIQICMSINTERPART',
    NFI_ALIQIPI: 'PRO_ALIQIPI',
    NFI_ALIQISS: 'PRO_ALIQISS',
    NFI_ALIQPIS: 'PRO_ALIQPIS',
    NFI_ALIQPISST: 'PRO_ALIQPISST',
    NFI_CEST: 'PRO_CEST',
    NFI_CLASSFISCAL: 'PRO_CLASSFISCAL',
    NFI_CODIGOBARRAS: 'PRO_CODIGOBARRAS',
    NFI_CODIGOFAB: 'PRO_CODIGOFAB',
    NFI_COMPOEBASEICMS: 'PRO_COMPOEBASEICMS',
    NFI_COMPOEBASEICMSST: 'PRO_COMPOEBASEICMSST',
    NFI_CONVERSAO: 'PRO_CONVERSAO',
    NFI_CSTCOFINS: 'PRO_CSTCOFINS',
    NFI_CSTICMS: 'PRO_CSTICMS',
    NFI_CSTIPI: 'PRO_CSTIPI',
    NFI_CSTPIS: 'PRO_CSTPIS',
    NFI_DESCMAX: 'PRO_DESCMAX',
    NFI_DESCRICAO: 'PRO_NOME',
    NFI_ENQUADRAMENTOIPI: 'PRO_ENQUADRAMENTOIPI',
    NFI_EXCECAO: 'PRO_EXCECAO',
    NFI_FCI: 'PRO_FCI',
    NFI_INCENTIVOISS: 'PRO_INCENTIVOISS',
    NFI_INDICADORISS: 'PRO_INDICADORISS',
    NFI_INFOADICIONAL: 'PRO_OBSERVACOES',
    NFI_LOCALIZACAO: 'PRO_LOCALIZACAO',
    NFI_MODICMS: 'PRO_MODICMS',
    NFI_MODICMSST: 'PRO_MODICMSST',
    NFI_ORIGEM: 'PRO_ORIGEM',
    NFI_PESO: 'PRO_PESO',
    NFI_PRECOCUSTO: 'PRO_PRECOCUSTO',
    NFI_PRODUTO: 'PRO_CODIGO',
    NFI_PRODUTOREAL: 'PRO_PRODUTOREAL',
    NFI_TIPO: 'PRO_TIPO',
    NFI_TIPOISS: 'PRO_TIPOISS',
    NFI_UNIDADE: 'PRO_UNIDADE',
    NFI_VALORUNIT: 'PRO_PRECOVENDA',
    CLF_DESCRICAO: 'CLF_DESCRICAO',
    ICM_DESCRICAO: 'ICM_DESCRICAO',
    IPI_DESCRICAO: 'IPI_DESCRICAO',
    ISS_DESCRICAO: 'ISS_DESCRICAO',
    PIS_DESCRICAO: 'PIS_DESCRICAO',
    PIS_DESCRICAO1: 'PIS_DESCRICAO1',
    PRO_COMPOSTO: 'PRO_COMPOSTO',
    PRO_ESTOQUEATUAL: 'PRO_ESTOQUEATUAL',
};

const vazio = {
    NFI_ALIQCOFINS: '0',
    NFI_ALIQCOFINSST: '0',
    NFI_ALIQFCP: '0',
    NFI_ALIQFCPST: '0',
    NFI_ALIQICMS: '0',
    NFI_ALIQICMSADICST: '0',
    NFI_ALIQICMSINTER: '0',
    NFI_ALIQICMSINTERPART: '0',
    NFI_ALIQICMSRED: '0',
    NFI_ALIQICMSST: '0',
    NFI_ALIQICMSSTRET: '0',
    NFI_ALIQII: '0',
    NFI_ALIQIPI: '0',
    NFI_ALIQISS: '0',
    NFI_ALIQPIS: '0',
    NFI_ALIQPISST: '0',
    NFI_ALMOXARIFADO: '',
    NFI_BASECOFINS: '0',
    NFI_BASECOFINSST: '0',
    NFI_BASEICMS: '0',
    NFI_BASEICMSRED: '0',
    NFI_BASEICMSST: '0',
    NFI_BASEICMSSTRET: '0',
    NFI_BASEII: '0',
    NFI_BASEIPI: '0',
    NFI_BASEISS: '0',
    NFI_BASEPIS: '0',
    NFI_BASEPISST: '0',
    NFI_BENEFICIO: '',
    NFI_CEST: '',
    NFI_CFOP: '',
    NFI_CIDADEISS: '',
    NFI_CLASSFISCAL: '',
    NFI_CODIGO: '',
    NFI_CODIGOBARRAS: '',
    NFI_CODIGOFAB: '',
    NFI_COMISSAO: '',
    NFI_COMPLEMENTO: '',
    NFI_COMPOEBASEICMS: 'N',
    NFI_COMPOEBASEICMSST: 'N',
    NFI_COMPOETOTAL: 'S',
    NFI_CONVERSAO: '',
    NFI_CSTCOFINS: '',
    NFI_CSTICMS: '',
    NFI_CSTIPI: '',
    NFI_CSTPIS: '',
    NFI_DESCMAX: '',
    NFI_DESCPORC: '0',
    NFI_DESCRICAO: '',
    NFI_DESCVALOR: '0',
    NFI_DESONERACAO: '',
    NFI_DICNPJ: '',
    NFI_DIDATA: '',
    NFI_DIDESEMBARACODATA: '',
    NFI_DIDESEMBARACOLOCAL: '',
    NFI_DIDESEMBARACOUF: '',
    NFI_DIEXPORTADORCOD: '',
    NFI_DIINTERMEDIO: '',
    NFI_DINUMERO: '',
    NFI_DITERCEIROUF: '',
    NFI_DITRANSPORTE: '',
    NFI_DIVALORAFRMM: '0',
    NFI_ENQUADRAMENTOIPI: '',
    NFI_EXCECAO: '0',
    NFI_EXCHAVEACESSO: '',
    NFI_EXDRAWBACK: '',
    NFI_EXQUANTIDADE: '',
    NFI_EXREGISTRO: '',
    NFI_FCI: '',
    NFI_INCENTIVOISS: 'N',
    NFI_INDICADORISS: '',
    NFI_INFOADICIONAL: '',
    NFI_LOCALIZACAO: '',
    NFI_LOTE: '',
    NFI_LUCROPORC: '0',
    NFI_LUCROVALOR: '0',
    NFI_MODICMS: '',
    NFI_MODICMSST: '',
    NFI_ORIGEM: '',
    NFI_PAISISS: '',
    NFI_PEDIDOCLIENTE: '',
    NFI_PEDIDOCLIENTEITEM: '',
    NFI_PESO: '0',
    NFI_PESOTOTAL: '0',
    NFI_PRECOCUSTO: '0',
    NFI_PRECOCUSTOTOTAL: '0',
    NFI_PROCESSOISS: '',
    NFI_PRODUTO: '',
    NFI_PRODUTOREAL: '',
    NFI_QUANTIDADE: 1,   // numero: texto o PettFieldFloat le como digitos (com 3 casas, '1' vira 0,001)
    NFI_QUANTIDADETROCA: '0',
    NFI_SEQUENCIA: '',
    NFI_SERVICOISS: '',
    NFI_SOMACOFINSST: 'N',
    NFI_SOMAPISST: 'N',
    NFI_TIPO: '',
    NFI_TIPOISS: '',
    NFI_UNIDADE: '',
    NFI_VALORACESSORIAS: '0',
    NFI_VALORADUANA: '0',
    NFI_VALORCOFINS: '0',
    NFI_VALORCOFINSST: '0',
    NFI_VALORCOMISSAO: '0',
    NFI_VALORFCP: '0',
    NFI_VALORFCPST: '0',
    NFI_VALORFRETE: '0',
    NFI_VALORICMS: '0',
    NFI_VALORICMSCREDSN: '0',
    NFI_VALORICMSDESONERADO: '0',
    NFI_VALORICMSST: '0',
    NFI_VALORICMSSTRET: '0',
    NFI_VALORICMSSUBSTITUTO: '0',
    NFI_VALORICMSUFDEST: '0',
    NFI_VALORICMSUFREMET: '0',
    NFI_VALORII: '0',
    NFI_VALORIOF: '0',
    NFI_VALORIPI: '0',
    NFI_VALORISS: '0',
    NFI_VALORISSDEDUCAO: '0',
    NFI_VALORISSDESCCOND: '0',
    NFI_VALORISSDESCINCOND: '0',
    NFI_VALORISSOUTROS: '0',
    NFI_VALORISSRETENCAO: '0',
    NFI_VALORPIS: '0',
    NFI_VALORPISST: '0',
    NFI_VALORSEGURO: '0',
    NFI_VALORTOTAL: '0',
    NFI_VALORTOTALBRUTO: '0',
    NFI_VALORTRIBUTOS: '0',
    NFI_VALORTRIBUTOSEST: '0',
    NFI_VALORTRIBUTOSFED: '0',
    NFI_VALORTRIBUTOSIMP: '0',
    NFI_VALORTRIBUTOSMUN: '0',
    NFI_VALORUNIT: '0',
    NFI_NOTA: '',
    // reforma tributaria (IBS/CBS/IS).
    NFI_ALIQCBS: '0',
    NFI_ALIQCBSCREDPRES: '0',
    NFI_ALIQCBSDIF: '0',
    NFI_ALIQCBSEFE: '0',
    NFI_ALIQCBSRED: '0',
    NFI_ALIQIBSCREDPRES: '0',
    NFI_ALIQIBSMUN: '0',
    NFI_ALIQIBSMUNDIF: '0',
    NFI_ALIQIBSMUNEFE: '0',
    NFI_ALIQIBSMUNRED: '0',
    NFI_ALIQIBSUF: '0',
    NFI_ALIQIBSUFDIF: '0',
    NFI_ALIQIBSUFEFE: '0',
    NFI_ALIQIBSUFRED: '0',
    NFI_ALIQIS: '0',
    NFI_ALIQISESP: '0',
    NFI_BASEIBSCBS: '0',
    NFI_BASEIS: '0',
    NFI_CBSCREDITOPRES: '',
    NFI_CLASSTRIBIBSCBS: '',
    NFI_CLASSTRIBIS: '',
    NFI_DFEREF: '',
    NFI_DFEREFITEM: '',
    NFI_IBSCREDITOPRES: '',
    NFI_VALORCBS: '0',
    NFI_VALORCBSCREDPRES: '0',
    NFI_VALORCBSCREDPRESSUS: '0',
    NFI_VALORCBSDEV: '0',
    NFI_VALORCBSDIF: '0',
    NFI_VALORIBS: '0',
    NFI_VALORIBSCREDPRES: '0',
    NFI_VALORIBSCREDPRESSUS: '0',
    NFI_VALORIBSMUN: '0',
    NFI_VALORIBSMUNDEV: '0',
    NFI_VALORIBSMUNDIF: '0',
    NFI_VALORIBSUF: '0',
    NFI_VALORIBSUFDEV: '0',
    NFI_VALORIBSUFDIF: '0',
    NFI_VALORIS: '0',
};

// Campos enviados ao salvar.
const transformarDados = (dados) => ({
    NFE_CODIGO: dados.NFI_NOTA || '',
    NFI_ALIQCOFINS: dados.NFI_ALIQCOFINS || '',
    NFI_ALIQCOFINSST: dados.NFI_ALIQCOFINSST || '',
    NFI_ALIQFCP: dados.NFI_ALIQFCP || '',
    NFI_ALIQFCPST: dados.NFI_ALIQFCPST || '',
    NFI_ALIQICMS: dados.NFI_ALIQICMS || '',
    NFI_ALIQICMSADICST: dados.NFI_ALIQICMSADICST || '',
    NFI_ALIQICMSINTER: dados.NFI_ALIQICMSINTER || '',
    NFI_ALIQICMSINTERPART: dados.NFI_ALIQICMSINTERPART || '',
    NFI_ALIQICMSRED: dados.NFI_ALIQICMSRED || '',
    NFI_ALIQICMSST: dados.NFI_ALIQICMSST || '',
    NFI_ALIQICMSSTRET: dados.NFI_ALIQICMSSTRET || '',
    NFI_ALIQII: dados.NFI_ALIQII || '',
    NFI_ALIQIPI: dados.NFI_ALIQIPI || '',
    NFI_ALIQISS: dados.NFI_ALIQISS || '',
    NFI_ALIQPIS: dados.NFI_ALIQPIS || '',
    NFI_ALIQPISST: dados.NFI_ALIQPISST || '',
    NFI_ALMOXARIFADO: dados.NFI_ALMOXARIFADO || '',
    NFI_BASECOFINS: dados.NFI_BASECOFINS || '',
    NFI_BASECOFINSST: dados.NFI_BASECOFINSST || '',
    NFI_BASEICMS: dados.NFI_BASEICMS || '',
    NFI_BASEICMSRED: dados.NFI_BASEICMSRED || '',
    NFI_BASEICMSST: dados.NFI_BASEICMSST || '',
    NFI_BASEICMSSTRET: dados.NFI_BASEICMSSTRET || '',
    NFI_BASEII: dados.NFI_BASEII || '',
    NFI_BASEIPI: dados.NFI_BASEIPI || '',
    NFI_BASEISS: dados.NFI_BASEISS || '',
    NFI_BASEPIS: dados.NFI_BASEPIS || '',
    NFI_BASEPISST: dados.NFI_BASEPISST || '',
    NFI_BENEFICIO: dados.NFI_BENEFICIO || '',
    NFI_CEST: dados.NFI_CEST || '',
    NFI_CFOP: dados.NFI_CFOP || '',
    NFI_CIDADEISS: dados.NFI_CIDADEISS || '',
    NFI_CLASSFISCAL: dados.NFI_CLASSFISCAL || '',
    NFI_CODIGO: dados.NFI_CODIGO || '',
    NFI_CODIGOBARRAS: dados.NFI_CODIGOBARRAS || '',
    NFI_CODIGOFAB: dados.NFI_CODIGOFAB || '',
    NFI_COMISSAO: dados.NFI_COMISSAO || '',
    NFI_COMPLEMENTO: dados.NFI_COMPLEMENTO || '',
    NFI_COMPOEBASEICMS: dados.NFI_COMPOEBASEICMS || '',
    NFI_COMPOEBASEICMSST: dados.NFI_COMPOEBASEICMSST || '',
    NFI_COMPOETOTAL: dados.NFI_COMPOETOTAL || '',
    NFI_CONVERSAO: dados.NFI_CONVERSAO || '',
    NFI_CSTCOFINS: dados.NFI_CSTCOFINS || '',
    NFI_CSTICMS: dados.NFI_CSTICMS || '',
    NFI_CSTIPI: dados.NFI_CSTIPI || '',
    NFI_CSTPIS: dados.NFI_CSTPIS || '',
    NFI_DESCMAX: dados.NFI_DESCMAX || '',
    NFI_DESCPORC: dados.NFI_DESCPORC || '',
    NFI_DESCRICAO: dados.NFI_DESCRICAO || '',
    NFI_DESCVALOR: dados.NFI_DESCVALOR || '',
    NFI_DESONERACAO: dados.NFI_DESONERACAO || '',
    NFI_DICNPJ: dados.NFI_DICNPJ || '',
    NFI_DIDATA: dados.NFI_DIDATA || '',
    NFI_DIDESEMBARACODATA: dados.NFI_DIDESEMBARACODATA || '',
    NFI_DIDESEMBARACOLOCAL: dados.NFI_DIDESEMBARACOLOCAL || '',
    NFI_DIDESEMBARACOUF: dados.NFI_DIDESEMBARACOUF || '',
    NFI_DIEXPORTADORCOD: dados.NFI_DIEXPORTADORCOD || '',
    NFI_DIINTERMEDIO: dados.NFI_DIINTERMEDIO || '',
    NFI_DINUMERO: dados.NFI_DINUMERO || '',
    NFI_DITERCEIROUF: dados.NFI_DITERCEIROUF || '',
    NFI_DITRANSPORTE: dados.NFI_DITRANSPORTE || '',
    NFI_DIVALORAFRMM: dados.NFI_DIVALORAFRMM || '',
    NFI_ENQUADRAMENTOIPI: dados.NFI_ENQUADRAMENTOIPI || '',
    NFI_EXCECAO: dados.NFI_EXCECAO || '',
    NFI_EXCHAVEACESSO: dados.NFI_EXCHAVEACESSO || '',
    NFI_EXDRAWBACK: dados.NFI_EXDRAWBACK || '',
    NFI_EXQUANTIDADE: dados.NFI_EXQUANTIDADE || '',
    NFI_EXREGISTRO: dados.NFI_EXREGISTRO || '',
    NFI_FCI: dados.NFI_FCI || '',
    NFI_INCENTIVOISS: dados.NFI_INCENTIVOISS || '',
    NFI_INDICADORISS: dados.NFI_INDICADORISS || '',
    NFI_INFOADICIONAL: dados.NFI_INFOADICIONAL || '',
    NFI_LOCALIZACAO: dados.NFI_LOCALIZACAO || '',
    NFI_LOTE: dados.NFI_LOTE || '',
    NFI_LUCROPORC: dados.NFI_LUCROPORC || '',
    NFI_LUCROVALOR: dados.NFI_LUCROVALOR || '',
    NFI_MODICMS: dados.NFI_MODICMS || '',
    NFI_MODICMSST: dados.NFI_MODICMSST || '',
    NFI_ORIGEM: dados.NFI_ORIGEM || '',
    NFI_PAISISS: dados.NFI_PAISISS || '',
    NFI_PEDIDOCLIENTE: dados.NFI_PEDIDOCLIENTE || '',
    NFI_PEDIDOCLIENTEITEM: dados.NFI_PEDIDOCLIENTEITEM || '',
    NFI_PESO: dados.NFI_PESO || '',
    NFI_PESOTOTAL: dados.NFI_PESOTOTAL || '',
    NFI_PRECOCUSTO: dados.NFI_PRECOCUSTO || '',
    NFI_PRECOCUSTOTOTAL: dados.NFI_PRECOCUSTOTOTAL || '',
    NFI_PROCESSOISS: dados.NFI_PROCESSOISS || '',
    NFI_PRODUTO: dados.NFI_PRODUTO || '',
    NFI_PRODUTOREAL: dados.NFI_PRODUTOREAL || '',
    NFI_QUANTIDADE: dados.NFI_QUANTIDADE || '',
    NFI_QUANTIDADETROCA: dados.NFI_QUANTIDADETROCA || '',
    NFI_SERVICOISS: dados.NFI_SERVICOISS || '',
    NFI_SOMACOFINSST: dados.NFI_SOMACOFINSST || '',
    NFI_SOMAPISST: dados.NFI_SOMAPISST || '',
    NFI_TIPO: dados.NFI_TIPO || '',
    NFI_TIPOISS: dados.NFI_TIPOISS || '',
    NFI_UNIDADE: dados.NFI_UNIDADE || '',
    NFI_VALORACESSORIAS: dados.NFI_VALORACESSORIAS || '',
    NFI_VALORADUANA: dados.NFI_VALORADUANA || '',
    NFI_VALORCOFINS: dados.NFI_VALORCOFINS || '',
    NFI_VALORCOFINSST: dados.NFI_VALORCOFINSST || '',
    NFI_VALORCOMISSAO: dados.NFI_VALORCOMISSAO || '',
    NFI_VALORFCP: dados.NFI_VALORFCP || '',
    NFI_VALORFCPST: dados.NFI_VALORFCPST || '',
    NFI_VALORFRETE: dados.NFI_VALORFRETE || '',
    NFI_VALORICMS: dados.NFI_VALORICMS || '',
    NFI_VALORICMSCREDSN: dados.NFI_VALORICMSCREDSN || '',
    NFI_VALORICMSDESONERADO: dados.NFI_VALORICMSDESONERADO || '',
    NFI_VALORICMSST: dados.NFI_VALORICMSST || '',
    NFI_VALORICMSSTRET: dados.NFI_VALORICMSSTRET || '',
    NFI_VALORICMSSUBSTITUTO: dados.NFI_VALORICMSSUBSTITUTO || '',
    NFI_VALORICMSUFDEST: dados.NFI_VALORICMSUFDEST || '',
    NFI_VALORICMSUFREMET: dados.NFI_VALORICMSUFREMET || '',
    NFI_VALORII: dados.NFI_VALORII || '',
    NFI_VALORIOF: dados.NFI_VALORIOF || '',
    NFI_VALORIPI: dados.NFI_VALORIPI || '',
    NFI_VALORISS: dados.NFI_VALORISS || '',
    NFI_VALORISSDEDUCAO: dados.NFI_VALORISSDEDUCAO || '',
    NFI_VALORISSDESCCOND: dados.NFI_VALORISSDESCCOND || '',
    NFI_VALORISSDESCINCOND: dados.NFI_VALORISSDESCINCOND || '',
    NFI_VALORISSOUTROS: dados.NFI_VALORISSOUTROS || '',
    NFI_VALORISSRETENCAO: dados.NFI_VALORISSRETENCAO || '',
    NFI_VALORPIS: dados.NFI_VALORPIS || '',
    NFI_VALORPISST: dados.NFI_VALORPISST || '',
    NFI_VALORSEGURO: dados.NFI_VALORSEGURO || '',
    NFI_VALORTOTAL: dados.NFI_VALORTOTAL || '',
    NFI_VALORTOTALBRUTO: dados.NFI_VALORTOTALBRUTO || '',
    NFI_VALORTRIBUTOS: dados.NFI_VALORTRIBUTOS || '',
    NFI_VALORTRIBUTOSEST: dados.NFI_VALORTRIBUTOSEST || '',
    NFI_VALORTRIBUTOSFED: dados.NFI_VALORTRIBUTOSFED || '',
    NFI_VALORTRIBUTOSIMP: dados.NFI_VALORTRIBUTOSIMP || '',
    NFI_VALORTRIBUTOSMUN: dados.NFI_VALORTRIBUTOSMUN || '',
    NFI_VALORUNIT: dados.NFI_VALORUNIT || '',
    NFI_NOTA: dados.NFI_NOTA || '',
    // reforma tributaria: so os campos digitados (base, aliquotas efetivas e valores sao calculados no Phill).
    NFI_ALIQCBS: dados.NFI_ALIQCBS || '',
    NFI_ALIQCBSCREDPRES: dados.NFI_ALIQCBSCREDPRES || '',
    NFI_ALIQCBSDIF: dados.NFI_ALIQCBSDIF || '',
    NFI_ALIQCBSRED: dados.NFI_ALIQCBSRED || '',
    NFI_ALIQIBSCREDPRES: dados.NFI_ALIQIBSCREDPRES || '',
    NFI_ALIQIBSMUN: dados.NFI_ALIQIBSMUN || '',
    NFI_ALIQIBSMUNDIF: dados.NFI_ALIQIBSMUNDIF || '',
    NFI_ALIQIBSMUNRED: dados.NFI_ALIQIBSMUNRED || '',
    NFI_ALIQIBSUF: dados.NFI_ALIQIBSUF || '',
    NFI_ALIQIBSUFDIF: dados.NFI_ALIQIBSUFDIF || '',
    NFI_ALIQIBSUFRED: dados.NFI_ALIQIBSUFRED || '',
    NFI_ALIQIS: dados.NFI_ALIQIS || '',
    NFI_ALIQISESP: dados.NFI_ALIQISESP || '',
    NFI_CBSCREDITOPRES: dados.NFI_CBSCREDITOPRES ?? '',
    NFI_CLASSTRIBIBSCBS: dados.NFI_CLASSTRIBIBSCBS || '',
    NFI_CLASSTRIBIS: dados.NFI_CLASSTRIBIS || '',
    NFI_DFEREF: dados.NFI_DFEREF || '',
    NFI_DFEREFITEM: dados.NFI_DFEREFITEM ?? '',
    NFI_IBSCREDITOPRES: dados.NFI_IBSCREDITOPRES ?? '',
    NFI_VALORCBSCREDPRES: dados.NFI_VALORCBSCREDPRES || '',
    NFI_VALORCBSCREDPRESSUS: dados.NFI_VALORCBSCREDPRESSUS || '',
    NFI_VALORCBSDEV: dados.NFI_VALORCBSDEV || '',
    NFI_VALORIBSCREDPRES: dados.NFI_VALORIBSCREDPRES || '',
    NFI_VALORIBSCREDPRESSUS: dados.NFI_VALORIBSCREDPRESSUS || '',
    NFI_VALORIBSMUNDEV: dados.NFI_VALORIBSMUNDEV || '',
    NFI_VALORIBSUFDEV: dados.NFI_VALORIBSUFDEV || '',
});

function NfesItens(props) {
    const { nfe, item, showModal, onCloseModal, aba, onAdicoesAlteradas } = props;
    // Depois de autorizada (protocolo), finalizada, cancelada ou inutilizada, a NF-e não pode mais ser alterada.
    const nfeAberta = nfe.NFE_STATUS==="A" && !nfe.NFE_PROTOCOLO;
    const { localizar, selecionar } = useLocalizar();
    const {
        disableFields,
        editar,
        excluir,
        inserir,
        registro: nfeItemModal,
        salvar,
        setRegistro: setNfeItemModal,
        visualizar,
    } = useTabela('firenet/nfes', vazio, ['NFE_CODIGO', 'NFI_CODIGO'], 'NFI_DESCRICAO', transformarDados, null, {
        ops: { visualizar: 'visualizarItem', inserir: 'inserirItem', atualizar: 'atualizarItem', excluir: 'excluirItem' },
        aoSalvar: onCloseModal, //devolve a NF-e atualizada para a tela de NF-e.
    });

    const { logout, empresaSelecionada } = useContext(AuthContext);
    // produto cuja regra fiscal ja esta no item: so reaplica a regra quando o produto muda (como no Firenet).
    const produtoRegra = useRef('');

    const [ showRegrasFiscaisLoc, setShowRegrasFiscaisLoc ] = useState(false);
    const [ abaAtiva, setAbaAtiva ] = useState(0);
    const [ adicoes, setAdicoes ] = useState([]);
    const [ adicao, setAdicao ] = useState(adicaoVazia);

    // item novo: almoxarifado padrao dos parametros (PAR_ALMOXARIFADOPADRAO), como o AfterInsert da TBNfeItens do Firenet.
    async function almoxarifadoPadrao() {
        const formData = new FormData();
        formData.set('op', 'parametros');
        formData.set('empresa', empresaSelecionada.value);
        try {
            const response = await Api.post('firenet/nfes', formData);
            if (response.data.erro === 'S') throw response;
            const p = response.data.msg ?? {};
            setNfeItemModal(prev => (String(prev.NFI_CODIGO ?? '') === '' && !prev.NFI_ALMOXARIFADO)
                ? { ...prev, NFI_ALMOXARIFADO: String(p.PAR_ALMOXARIFADOPADRAO ?? ''), ALM_DESCRICAO: p.ALM_DESCRICAO ?? '' }
                : prev);
        } catch (error) {
            tratarCatch('NfesItens parametros', error, logout);
        }
    }

    // Adicoes da DI (gravadas na hora, fora do Salvar do item): as ops devolvem a lista do item.
    async function executarAdicao(op, campos = {}) {
        const formData = new FormData();
        formData.set('op', op);
        formData.set('empresa', empresaSelecionada.value);
        formData.set('NFE_CODIGO', nfe.NFE_CODIGO);
        formData.set('NFI_CODIGO', item.NFI_CODIGO);
        Object.entries(campos).forEach(([ campo, valor ]) => formData.set(campo, valor ?? ''));
        try {
            const response = await Api.post('firenet/nfes', formData);
            if (response.data.erro === 'S') throw response;
            const lista = response.data.msg ?? [];
            setAdicoes(lista);
            if (op !== 'adicoes') onAdicoesAlteradas?.(item.NFI_CODIGO, lista.length);
            return true;
        } catch (error) {
            tratarCatch('NfesItens ' + op, error, logout);
            return false;
        }
    }

    async function salvarAdicao() {
        const ok = adicao.NFA_CODIGO
            ? await executarAdicao('adicaoatualizar', adicao)
            : await executarAdicao('adicaoinserir', adicao);
        // na inclusao, ja sugere a proxima sequencia da mesma adicao.
        if (ok) setAdicao(adicao.NFA_CODIGO ? adicaoVazia : { ...adicaoVazia, NFA_NUMERO: adicao.NFA_NUMERO, NFA_FABRICANTE: adicao.NFA_FABRICANTE,
            NFA_SEQUENCIA: String(Number(adicao.NFA_SEQUENCIA || 0) + 1) });
    }

    async function excluirAdicao() {
        if (await PettMensagem.confirmar('Excluir a adição?', 'Adição ' + adicao.NFA_NUMERO + ', sequência ' + adicao.NFA_SEQUENCIA))
            if (await executarAdicao('adicaoexcluir', { NFA_CODIGO: adicao.NFA_CODIGO })) setAdicao(adicaoVazia);
    }

    const editarAdicao = (linha) => {
        if (!nfeAberta) return;
        const texto = (v) => (v === null || v === undefined) ? '' : String(v);
        setAdicao({ NFA_CODIGO: linha.NFA_CODIGO, NFA_NUMERO: texto(linha.NFA_NUMERO), NFA_SEQUENCIA: texto(linha.NFA_SEQUENCIA),
            NFA_FABRICANTE: texto(linha.NFA_FABRICANTE), NFA_DESCONTODI: texto(linha.NFA_DESCONTODI || '0'), NFA_DRAWBACK: texto(linha.NFA_DRAWBACK) });
    };

    const itemSalvo = String(nfeItemModal?.NFI_CODIGO ?? '') !== '';
    const temDI = String(nfeItemModal?.NFI_DINUMERO ?? '').trim() !== '';

    // Campos da reforma tributaria pela regra fiscal (op regrafiscal do Phill): a do produto ou, com regra, a escolhida no botao.
    async function buscarRegraFiscal(campos) {
        const formData = new FormData();
        formData.set('op','regrafiscal');
        formData.set('empresa',empresaSelecionada.value);
        formData.set('NFE_CODIGO',nfe.NFE_CODIGO);
        for (const campo in campos) formData.set(campo, campos[campo]);
        try {
            const response = await Api.post('firenet/nfes',formData);
            if (response.data.erro==='S') throw response;
            setNfeItemModal(prev => ({ ...prev, ...response.data.msg }));
        } catch (error) {
            tratarCatch('NfesItens regrafiscal',error,logout);
        }
    }

    // regra do produto: so quando o produto muda (como no Firenet).
    function aplicarRegraFiscal(produto) {
        const codigo = String(produto ?? '');
        if (codigo==='' || codigo===produtoRegra.current) return;
        produtoRegra.current = codigo;
        buscarRegraFiscal({ PRO_CODIGO: codigo });
    }

    // "Aplicar outra regra fiscal": so CBS, reducoes e classificacoes (PngBitBtn1Click do FormNfeItens do Firenet).
    function regrasFiscaisLocClose(data) {
        setShowRegrasFiscaisLoc(false);
        if (data.LOC===true) buscarRegraFiscal({ RGF_CODIGO: data.RGF_CODIGO });
    }

    // tabela de preco da capa (NFE_TABELAPRECO, copiada do cliente pelo Phill): V = preco de venda, 1 a 6 = tabelas 1 a 6 do produto.
    const tabelaPreco = String(nfe?.NFE_TABELAPRECO ?? '').trim();
    const campoPreco = ['1','2','3','4','5','6'].includes(tabelaPreco) ? 'PRO_PRECO' + tabelaPreco : 'PRO_PRECOVENDA';
    const mapaProdutosCliente = { ...mapaProdutos, NFI_VALORUNIT: campoPreco };

    async function produtoBlur(e) {
        const codigo = e.target.value;
        await localizar(PRODUTOS, codigo, setNfeItemModal, mapaProdutosCliente);
        aplicarRegraFiscal(codigo);
    }

    function produtosLocClose(data) {
        selecionar(data, setNfeItemModal, mapaProdutosCliente);
        setShowProdutosLoc(false);
        if (data.LOC===true) aplicarRegraFiscal(data.PRO_CODIGO);
    }

    // Handlers que chamam os métodos do Hook passando contexto local
    const hExcluir  = () => excluir({ ...nfeItemModal, NFE_CODIGO: nfe.NFE_CODIGO }, onCloseModal);
    const hCancelar = () => onCloseModal({});

    const [ showAlmoxarifadosLoc, setShowAlmoxarifadosLoc ] = useState(false);
    const [ showBeneficiosLoc, setShowBeneficiosLoc ] = useState(false);
    const [ showCidadesLoc, setShowCidadesLoc ] = useState(false);
    const [ showClassFiscalLoc, setShowClassFiscalLoc ] = useState(false);
    const [ showIcmsLoc, setShowIcmsLoc ] = useState(false);
    const [ showIpiLoc, setShowIpiLoc ] = useState(false);
    const [ showIssLoc, setShowIssLoc ] = useState(false);
    const [ showPaisesLoc, setShowPaisesLoc ] = useState(false);
    const [ showPisLoc, setShowPisLoc ] = useState(false);
    const [ showCofinsLoc, setShowCofinsLoc ] = useState(false);
    const [ showNaturezasLoc, setShowNaturezasLoc ] = useState(false);
    const [ showProdutosLoc, setShowProdutosLoc ] = useState(false);

    // Ao abrir o modal: item existente é carregado (editável só se a NF-e estiver em aberto), item novo recebe os padrões da NF-e.
    useEffect(() => {
        produtoRegra.current = String(item.NFI_PRODUTO ?? '');
        setAbaAtiva(aba ?? 0);
        setAdicoes([]);
        setAdicao(adicaoVazia);
        if (item.NFI_CODIGO!=="") {
            const chave = { NFE_CODIGO: nfe.NFE_CODIGO, NFI_CODIGO: item.NFI_CODIGO };
            nfeAberta ? editar(chave) : visualizar(chave);
            executarAdicao('adicoes');
        } else {
            inserir({ NFI_CFOP: nfe.NFE_CFOP, NFI_NOTA: nfe.NFE_CODIGO });
            almoxarifadoPadrao();
        }
        //eslint-disable-next-line
    },[item]);

    const tituloItem = itemSalvo
        ? 'Item ' + (nfeItemModal.NFI_SEQUENCIA ?? '') + ' da NF-e ' + nfe.NFE_CODIGO
        : 'Incluir item na NF-e ' + nfe.NFE_CODIGO;

    return <>
        <PettIf condicional={nfeItemModal} >
            <PettModal show={showModal} title={tituloItem} size="xl" fechar={false}>
                <div className="row g-2 mb-3">
                    <div className="col-lg-8 col-12 d-flex flex-column gap-2">
                        <div className="item-bloco">
                            <div className="item-secao">Produto</div>
                            <div className="row g-1 mb-1">
                                <PettFieldLoc size="col-md-3 col-4" label="PRODUTO" name="NFI_PRODUTO" value={nfeItemModal.NFI_PRODUTO} set={setNfeItemModal} onClick={() => setShowProdutosLoc(true)} onBlur={produtoBlur} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldText size="col-md-9 col-8" label="NOME PRODUTO" name="NFI_DESCRICAO" value={nfeItemModal.NFI_DESCRICAO} readOnly disabled/>
                            </div>
                            <div className="row g-1 mb-1">
                                <PettFieldText size="col-12" label="COMPLEMENTO" name="NFI_COMPLEMENTO" value={nfeItemModal.NFI_COMPLEMENTO} set={setNfeItemModal} readOnly={disableFields} disabled={disableFields}/>
                            </div>
                            <div className="row g-1 mb-1">
                                <PettFieldText size="col-md-3 col-6" label="CÓDIGO FAB." name="NFI_CODIGOFAB" value={nfeItemModal.NFI_CODIGOFAB} readOnly disabled/>
                                <PettFieldText size="col-md-3 col-6" label="CÓDIGO BARRAS" name="NFI_CODIGOBARRAS" value={nfeItemModal.NFI_CODIGOBARRAS} readOnly disabled/>
                                <PettFieldText size="col-md-2 col-4" label="UNIDADE" name="NFI_UNIDADE" value={nfeItemModal.NFI_UNIDADE} readOnly disabled/>
                                <PettFieldText size="col-md-2 col-4" label="TIPO" name="NFI_TIPO" value={nfeItemModal.NFI_TIPO} readOnly disabled/>
                                <PettFieldText size="col-md-2 col-4" label="COMPOSTO" name="PRO_COMPOSTO" value={nfeItemModal.PRO_COMPOSTO==='S' ? 'SIM' : nfeItemModal.PRO_COMPOSTO==='N' ? 'NÃO' : nfeItemModal.PRO_COMPOSTO} readOnly disabled/>
                            </div>
                            <div className="row g-1 mb-1">
                                <PettFieldLoc size="col-md-3 col-4" label="ALMOXARIFADO" name="NFI_ALMOXARIFADO" value={nfeItemModal.NFI_ALMOXARIFADO} set={setNfeItemModal} onClick={() => setShowAlmoxarifadosLoc(true)} onBlur={(e) => localizar(ALMOXARIFADOS, e.target.value, setNfeItemModal, mapaAlmoxarifados)} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldText size="col-md-6 col-8" label="DESCRIÇÃO ALMOXARIFADO" name="ALM_DESCRICAO" value={nfeItemModal.ALM_DESCRICAO} readOnly disabled/>
                                <PettFieldText size="col-md-3 col-12" label="ESTOQUE ATUAL" name="PRO_ESTOQUEATUAL" value={nfeItemModal.PRO_ESTOQUEATUAL} readOnly disabled/>
                            </div>
                            <div className="row g-1">
                                <PettFieldText size="col-md-4 col-4" label="LOTE" name="NFI_LOTE" value={nfeItemModal.NFI_LOTE} set={setNfeItemModal} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldFloat size="col-md-4 col-4" label="PESO" name="NFI_PESO" value={nfeItemModal.NFI_PESO} set={setNfeItemModal} minDigits={3} maxDigits={3} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldText size="col-md-4 col-4" label="CÓD. CEST" name="NFI_CEST" value={nfeItemModal.NFI_CEST} set={setNfeItemModal} readOnly={disableFields} disabled={disableFields}/>
                            </div>
                        </div>

                        <div className="item-bloco">
                            <div className="item-secao">Fiscal e pedido do cliente</div>
                            <div className="row g-1 mb-1">
                                <PettFieldLoc size="col-md-3 col-4" label="CFOP" name="NFI_CFOP" value={nfeItemModal.NFI_CFOP} set={setNfeItemModal} onClick={() => setShowNaturezasLoc(true)} onBlur={(e) => localizar(NATUREZAS, e.target.value, setNfeItemModal, mapaNaturezas)} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldText size="col-md-9 col-8" label="DESCRIÇÃO CFOP" name="NAT_DESCRICAO" value={nfeItemModal.NAT_DESCRICAO} readOnly disabled/>
                            </div>
                            <div className="row g-1 mb-1">
                                <PettFieldLoc size="col-md-3 col-4" label="CLASS. FISCAL" name="NFI_CLASSFISCAL" value={nfeItemModal.NFI_CLASSFISCAL} set={setNfeItemModal} onClick={() => setShowClassFiscalLoc(true)} onBlur={(e) => localizar(CLASSFISCAL, e.target.value, setNfeItemModal, mapaClassFiscal)} readOnly={disableFields} disabled={disableFields} mask="99999999"/>
                                <PettFieldText size="col-md-7 col-8" label="DESCRIÇÃO CLASS. FISCAL" name="CLF_DESCRICAO" value={nfeItemModal.CLF_DESCRICAO} readOnly disabled/>
                                <PettFieldText size="col-md-2 col-12" label="EXCEÇÃO" name="NFI_EXCECAO" value={nfeItemModal.NFI_EXCECAO} readOnly disabled/>
                            </div>
                            <div className="row g-1">
                                <PettFieldLoc size="col-md-4 col-12" label="BENEFÍCIO" name="NFI_BENEFICIO" value={nfeItemModal.NFI_BENEFICIO} set={setNfeItemModal} onClick={() => setShowBeneficiosLoc(true)} readOnly disabled={disableFields}/>
                                <PettFieldText size="col-md-4 col-6" label="PEDIDO CLIENTE" name="NFI_PEDIDOCLIENTE" value={nfeItemModal.NFI_PEDIDOCLIENTE} set={setNfeItemModal} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldText size="col-md-4 col-6" label="ITEM PEDIDO CLIENTE" name="NFI_PEDIDOCLIENTEITEM" value={nfeItemModal.NFI_PEDIDOCLIENTEITEM} set={setNfeItemModal} readOnly={disableFields} disabled={disableFields}/>
                            </div>
                        </div>
                    </div>

                    <div className="col-lg-4 col-12">
                        <div className="item-bloco h-100">
                            <div className="item-secao">Quantidade e valores</div>
                            <div className="row g-1 mb-1">
                                <PettFieldFloat size="col-6" label="QUANTIDADE" name="NFI_QUANTIDADE" value={nfeItemModal.NFI_QUANTIDADE} set={setNfeItemModal} minDigits={3} maxDigits={3} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldMoney size="col-6" label="VALOR UNITÁRIO" name="NFI_VALORUNIT" value={nfeItemModal.NFI_VALORUNIT} set={setNfeItemModal} readOnly={disableFields} disabled={disableFields}/>
                            </div>
                            <div className="row g-1 mb-1">
                                <PettFieldFloat size="col-6" label="% DESCONTO" name="NFI_DESCPORC" value={nfeItemModal.NFI_DESCPORC} set={setNfeItemModal} minDigits={2} maxDigits={2} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldMoney size="col-6" label="VALOR DESCONTO" name="NFI_DESCVALOR" value={nfeItemModal.NFI_DESCVALOR} set={setNfeItemModal} readOnly={disableFields} disabled={disableFields}/>
                            </div>
                            <div className="row g-1 mb-1">
                                <PettFieldMoney size="col-6" label="VALOR FRETE" name="NFI_VALORFRETE" value={nfeItemModal.NFI_VALORFRETE} set={setNfeItemModal} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldMoney size="col-6" label="VALOR SEGURO" name="NFI_VALORSEGURO" value={nfeItemModal.NFI_VALORSEGURO} set={setNfeItemModal} readOnly={disableFields} disabled={disableFields}/>
                            </div>
                            <div className="row g-1 mb-1">
                                <PettFieldMoney size="col-6" label="VALOR ACESSÓRIAS" name="NFI_VALORACESSORIAS" value={nfeItemModal.NFI_VALORACESSORIAS} set={setNfeItemModal} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldMoney size="col-6" label="VALOR COMISSÃO" name="NFI_VALORCOMISSAO" value={nfeItemModal.NFI_VALORCOMISSAO} readOnly disabled/>
                            </div>
                            <div className="row g-1 mb-1">
                                <PettFieldMoney size="col-6" label="TOTAL BRUTO" name="NFI_VALORTOTALBRUTO" value={nfeItemModal.NFI_VALORTOTALBRUTO} readOnly disabled/>
                                <PettFieldMoney size="col-6" label="VALOR TRIBUTOS" name="NFI_VALORTRIBUTOS" value={nfeItemModal.NFI_VALORTRIBUTOS} readOnly disabled/>
                            </div>
                            <div className="row g-1 item-total">
                                <PettFieldMoney size="col-12" label="VALOR TOTAL DO ITEM" name="NFI_VALORTOTAL" value={nfeItemModal.NFI_VALORTOTAL} inputClass="fw-bold" readOnly disabled/>
                            </div>
                        </div>
                    </div>
                </div>

                <PettTab activeIndex={abaAtiva} onTabChange={setAbaAtiva}>
                    <PettTabPanel header="ICMS">
                        <div className="row g-1">
                            <PettFieldLoc size="col-lg-2 col-md-2 col-sm-12" label="CST ICMS" name="NFI_CSTICMS" value={nfeItemModal.NFI_CSTICMS} set={setNfeItemModal} onClick={() => setShowIcmsLoc(true)} onBlur={(e) => localizar(ICMS, e.target.value, setNfeItemModal, mapaIcms)} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldText size="col-lg-4 col-md-4 col-sm-12" label="DESCRIÇÃO CST ICMS" name="ICM_DESCRICAO" value={nfeItemModal.ICM_DESCRICAO} readOnly disabled/>                           
                            <PettFieldDrop size="col-lg-6 col-md-6 col-sm-12" label="ORIGEM" name="NFI_ORIGEM" value={nfeItemModal.NFI_ORIGEM} set={setNfeItemModal} options={selectOrigem} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldDrop size="col-lg-6 col-md-6 col-sm-12" label="MODALIDADE" name="NFI_MODICMS" value={nfeItemModal.NFI_MODICMS} set={setNfeItemModal} options={selectModalidade} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldDrop size="col-lg-6 col-md-6 col-sm-12" label="MODALIDADE ST" name="NFI_MODICMSST" value={nfeItemModal.NFI_MODICMSST} set={setNfeItemModal} options={selectModalidadeST} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldDrop size="col-lg-2 col-md-3 col-sm-4" label="COMPÕE BASE" name="NFI_COMPOEBASEICMS" value={nfeItemModal.NFI_COMPOEBASEICMS} set={setNfeItemModal} options={selectSimNao} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldDrop size="col-lg-2 col-md-3 col-sm-4" label="COMPÕE BASE ST" name="NFI_COMPOEBASEICMSST" value={nfeItemModal.NFI_COMPOEBASEICMSST} set={setNfeItemModal} options={selectSimNao} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="BASE CÁLCULO" name="NFI_BASEICMS" value={nfeItemModal.NFI_BASEICMS} readOnly disabled/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="BASE CÁLCULO ST" name="NFI_BASEICMSST" value={nfeItemModal.NFI_BASEICMSST} readOnly disabled/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. ICMS" name="NFI_ALIQICMS" value={nfeItemModal.NFI_ALIQICMS} set={setNfeItemModal} minDigits={2} maxDigits={2} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. INTERESTADUAL" name="NFI_ALIQICMSINTER" value={nfeItemModal.NFI_ALIQICMSINTER} set={setNfeItemModal} minDigits={2} maxDigits={2} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. INT. PARTILHA" name="NFI_ALIQICMSINTERPART" value={nfeItemModal.NFI_ALIQICMSINTERPART} set={setNfeItemModal} minDigits={2} maxDigits={2} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. ICMS ST" name="NFI_ALIQICMSST" value={nfeItemModal.NFI_ALIQICMSST} set={setNfeItemModal} minDigits={2} maxDigits={2} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="% RED. BASE ICMS" name="NFI_ALIQICMSRED" value={nfeItemModal.NFI_ALIQICMSRED} set={setNfeItemModal} minDigits={2} maxDigits={4} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="MARGEM ADIC. ST" name="NFI_ALIQICMSADICST" value={nfeItemModal.NFI_ALIQICMSADICST} set={setNfeItemModal} minDigits={2} maxDigits={2} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. FCP" name="NFI_ALIQFCP" value={nfeItemModal.NFI_ALIQFCP} set={setNfeItemModal} minDigits={2} maxDigits={2} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. FCP ST" name="NFI_ALIQFCPST" value={nfeItemModal.NFI_ALIQFCPST} set={setNfeItemModal} minDigits={2} maxDigits={2} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR ICMS" name="NFI_VALORICMS" value={nfeItemModal.NFI_VALORICMS} readOnly disabled/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR ICMS ST" name="NFI_VALORICMSST" value={nfeItemModal.NFI_VALORICMSST} readOnly disabled/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="ICMS REMETENTE" name="NFI_VALORICMSUFREMET" value={nfeItemModal.NFI_VALORICMSUFREMET} readOnly disabled/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="ICMS DESTINATÁRIO" name="NFI_VALORICMSUFDEST" value={nfeItemModal.NFI_VALORICMSUFDEST} readOnly disabled/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR FCP" name="NFI_VALORFCP" value={nfeItemModal.NFI_VALORFCP} readOnly disabled/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR FCP ST" name="NFI_VALORFCPST" value={nfeItemModal.NFI_VALORFCPST} readOnly disabled/>
                        </div>
                    </PettTabPanel>
                    <PettTabPanel header="IPI">
                        <div className="row g-1">
                            <PettFieldLoc size="col-lg-2 col-md-2 col-sm-12" label="CST IPI" name="NFI_CSTIPI" value={nfeItemModal.NFI_CSTIPI} set={setNfeItemModal} onClick={() => setShowIpiLoc(true)} onBlur={(e) => localizar(IPI, e.target.value, setNfeItemModal, mapaIpi)} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldText size="col-lg-4 col-md-4 col-sm-12" label="DESCRIÇÃO CST IPI" name="IPI_DESCRICAO" value={nfeItemModal.IPI_DESCRICAO} readOnly disabled/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="BASE CALC." name="NFI_BASEIPI" value={nfeItemModal.NFI_BASEIPI} readOnly disabled/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR IPI" name="NFI_VALORIPI" value={nfeItemModal.NFI_VALORIPI} readOnly disabled/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. IPI" name="NFI_ALIQIPI" value={nfeItemModal.NFI_ALIQIPI} set={setNfeItemModal} minDigits={2} maxDigits={2} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldText size="col-lg-2 col-md-3 col-sm-4" label="ENQUADRAMENTO" name="NFI_ENQUADRAMENTOIPI" value={nfeItemModal.NFI_ENQUADRAMENTOIPI} set={setNfeItemModal} readOnly={disableFields} disabled={disableFields} keyfilter="int"/>
                        </div>
                    </PettTabPanel>
                    <PettTabPanel header="PIS">
                        <div className="row g-1">
                            <PettFieldLoc size="col-lg-2 col-md-2 col-sm-12" label="CST PIS" name="NFI_CSTPIS" value={nfeItemModal.NFI_CSTPIS} set={setNfeItemModal} onClick={() => setShowPisLoc(true)} onBlur={(e) => localizar(PISCOFINS, e.target.value, setNfeItemModal, mapaPis)} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldText size="col-lg-4 col-md-4 col-sm-12" label="DESCRIÇÃO CST PIS" name="PIS_DESCRICAO" value={nfeItemModal.PIS_DESCRICAO} readOnly disabled/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="BASE CALC." name="NFI_BASEPIS" value={nfeItemModal.NFI_BASEPIS} readOnly disabled/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR PIS" name="NFI_VALORPIS" value={nfeItemModal.NFI_VALORPIS} readOnly disabled/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. PIS" name="NFI_ALIQPIS" value={nfeItemModal.NFI_ALIQPIS} set={setNfeItemModal} minDigits={2} maxDigits={2} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="BASE CALC. ST" name="NFI_BASEPISST" value={nfeItemModal.NFI_BASEPISST} readOnly disabled/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR PIS ST" name="NFI_VALORPISST" value={nfeItemModal.NFI_VALORPISST} readOnly disabled/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. PIS ST" name="NFI_ALIQPISST" value={nfeItemModal.NFI_ALIQPISST} set={setNfeItemModal} minDigits={2} maxDigits={2} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldDrop size="col-lg-2 col-md-3 col-sm-4" label="COMPÕE TOTAL" name="NFI_SOMAPISST" value={nfeItemModal.NFI_SOMAPISST} set={setNfeItemModal} options={selectSimNao} readOnly={disableFields} disabled={disableFields}/>
                        </div>
                    </PettTabPanel>
                    <PettTabPanel header="COFINS">
                        <div className="row g-1">
                            <PettFieldLoc size="col-lg-2 col-md-2 col-sm-12" label="CST COFINS" name="NFI_CSTCOFINS" value={nfeItemModal.NFI_CSTCOFINS} set={setNfeItemModal} onClick={() => setShowCofinsLoc(true)} onBlur={(e) => localizar(PISCOFINS, e.target.value, setNfeItemModal, mapaCofins)} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldText size="col-lg-4 col-md-4 col-sm-12" label="DESCRIÇÃO CST COFINS" name="PIS_DESCRICAO1" value={nfeItemModal.PIS_DESCRICAO1} readOnly disabled/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="BASE CALC." name="NFI_BASECOFINS" value={nfeItemModal.NFI_BASECOFINS} readOnly disabled/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR COFINS" name="NFI_VALORCOFINS" value={nfeItemModal.NFI_VALORCOFINS} readOnly disabled/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. COFINS" name="NFI_ALIQCOFINS" value={nfeItemModal.NFI_ALIQCOFINS} set={setNfeItemModal} minDigits={2} maxDigits={2} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="BASE CALC. ST" name="NFI_BASECOFINSST" value={nfeItemModal.NFI_BASECOFINSST} readOnly disabled/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR COFINS ST" name="NFI_VALORCOFINSST" value={nfeItemModal.NFI_VALORCOFINSST} readOnly disabled/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. COFINS ST" name="NFI_ALIQCOFINSST" value={nfeItemModal.NFI_ALIQCOFINSST} set={setNfeItemModal} minDigits={2} maxDigits={2} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldDrop size="col-lg-2 col-md-3 col-sm-4" label="COMPÕE TOTAL" name="NFI_SOMACOFINSST" value={nfeItemModal.NFI_SOMACOFINSST} set={setNfeItemModal} options={selectSimNao} readOnly={disableFields} disabled={disableFields}/>
                        </div>
                    </PettTabPanel>
                    <PettTabPanel header="ISS">
                        <div className="row g-1">
                            <PettFieldLoc size="col-lg-2 col-md-2 col-sm-12" label="TIPO SERVIÇO" name="NFI_TIPOISS" value={nfeItemModal.NFI_TIPOISS} set={setNfeItemModal} onClick={() => setShowIssLoc(true)} onBlur={(e) => localizar(ISS, e.target.value, setNfeItemModal, mapaIss)} mask="999999" readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldText size="col-lg-4 col-md-4 col-sm-12" label="DESCRIÇÃO TIPO SERVIÇO" name="ISS_DESCRICAO" value={nfeItemModal.ISS_DESCRICAO} readOnly disabled/>
                            <PettFieldDrop size="col-lg-6 col-md-6 col-sm-12" label="INDICADOR ISS" name="NFI_INDICADORISS" value={nfeItemModal.NFI_INDICADORISS} set={setNfeItemModal} options={selectIndicadorIss} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldDrop size="col-lg-6 col-md-6 col-sm-12" label="INCENTIVO FISCAL" name="NFI_INCENTIVOISS" value={nfeItemModal.NFI_INCENTIVOISS} set={setNfeItemModal} options={selectSimNao} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. ISS" name="NFI_ALIQISS" value={nfeItemModal.NFI_ALIQISS} set={setNfeItemModal} minDigits={2} maxDigits={2} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="BASE CALC." name="NFI_BASEISS" value={nfeItemModal.NFI_BASEISS} readOnly disabled/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR ISS" name="NFI_VALORISS" value={nfeItemModal.NFI_VALORISS} readOnly disabled/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR DEDUÇÃO" name="NFI_VALORISSDEDUCAO" value={nfeItemModal.NFI_VALORISSDEDUCAO} set={setNfeItemModal} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR RETENÇÃO" name="NFI_VALORISSRETENCAO" value={nfeItemModal.NFI_VALORISSRETENCAO} set={setNfeItemModal} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR OUTROS" name="NFI_VALORISSOUTROS" value={nfeItemModal.NFI_VALORISSOUTROS} set={setNfeItemModal} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR DESC. COND." name="NFI_VALORISSDESCCOND" value={nfeItemModal.NFI_VALORISSDESCCOND} set={setNfeItemModal} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR DESC. INCOND." name="NFI_VALORISSDESCINCOND" value={nfeItemModal.NFI_VALORISSDESCINCOND} set={setNfeItemModal} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldLoc size="col-lg-2 col-md-3 col-sm-4" label="CIDADE FG" name="NFI_CIDADEISS" value={nfeItemModal.NFI_CIDADEISS} set={setNfeItemModal} onClick={() => setShowCidadesLoc(true)} readOnly disabled={disableFields}/>
                            <PettFieldLoc size="col-lg-2 col-md-3 col-sm-4" label="PAIS FG" name="NFI_PAISISS" value={nfeItemModal.NFI_PAISISS} set={setNfeItemModal} onClick={() => setShowPaisesLoc(true)} readOnly disabled={disableFields}/>
                            <PettFieldText size="col-lg-2 col-md-3 col-sm-4" label="PROCESSO" name="NFI_PROCESSOISS" value={nfeItemModal.NFI_PROCESSOISS} set={setNfeItemModal} readOnly={disableFields} disabled={disableFields}/>
                        </div>
                    </PettTabPanel>
                    <PettTabPanel header="IBS/CBS">
                        <PettIf condicional={!disableFields}>
                            <div className="mb-2">
                                <PettButton caption="Aplicar outra regra fiscal" icone="search" click={() => setShowRegrasFiscaisLoc(true)}/>
                            </div>
                        </PettIf>
                        <div className="row g-1">
                            <PettFieldText size="col-lg-2 col-md-3 col-sm-4" label="CLASS. TRIBUTÁRIA" name="NFI_CLASSTRIBIBSCBS" value={nfeItemModal.NFI_CLASSTRIBIBSCBS} set={setNfeItemModal} keyfilter="int" readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldText size="col-lg-2 col-md-3 col-sm-4" label="CRÉD. PRES. IBS" name="NFI_IBSCREDITOPRES" value={nfeItemModal.NFI_IBSCREDITOPRES} set={setNfeItemModal} keyfilter="int" readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldText size="col-lg-2 col-md-3 col-sm-4" label="CRÉD. PRES. CBS" name="NFI_CBSCREDITOPRES" value={nfeItemModal.NFI_CBSCREDITOPRES} set={setNfeItemModal} keyfilter="int" readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldText size="col-lg-4 col-md-6 col-sm-8" label="DFE REF" name="NFI_DFEREF" value={nfeItemModal.NFI_DFEREF} set={setNfeItemModal} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldText size="col-lg-2 col-md-3 col-sm-4" label="DFE REF ITEM" name="NFI_DFEREFITEM" value={nfeItemModal.NFI_DFEREFITEM} set={setNfeItemModal} keyfilter="int" readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="BASE IBS/CBS" name="NFI_BASEIBSCBS" value={nfeItemModal.NFI_BASEIBSCBS} readOnly disabled/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR TOTAL IBS" name="NFI_VALORIBS" value={nfeItemModal.NFI_VALORIBS} readOnly disabled/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR CBS" name="NFI_VALORCBS" value={nfeItemModal.NFI_VALORCBS} readOnly disabled/>
                        </div>
                        <div className="row g-1 mt-2">
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. IBS MUN." name="NFI_ALIQIBSMUN" value={nfeItemModal.NFI_ALIQIBSMUN} set={setNfeItemModal} minDigits={2} maxDigits={4} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. IBS MUN. DIF." name="NFI_ALIQIBSMUNDIF" value={nfeItemModal.NFI_ALIQIBSMUNDIF} set={setNfeItemModal} minDigits={2} maxDigits={4} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. IBS MUN. RED." name="NFI_ALIQIBSMUNRED" value={nfeItemModal.NFI_ALIQIBSMUNRED} set={setNfeItemModal} minDigits={2} maxDigits={4} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. IBS MUN. EFET." name="NFI_ALIQIBSMUNEFE" value={nfeItemModal.NFI_ALIQIBSMUNEFE} minDigits={2} maxDigits={4} readOnly disabled/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR IBS MUN. DEV." name="NFI_VALORIBSMUNDEV" value={nfeItemModal.NFI_VALORIBSMUNDEV} set={setNfeItemModal} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR IBS MUN. DIF." name="NFI_VALORIBSMUNDIF" value={nfeItemModal.NFI_VALORIBSMUNDIF} readOnly disabled/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR IBS MUN." name="NFI_VALORIBSMUN" value={nfeItemModal.NFI_VALORIBSMUN} readOnly disabled/>
                        </div>
                        <div className="row g-1 mt-2">
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. IBS UF" name="NFI_ALIQIBSUF" value={nfeItemModal.NFI_ALIQIBSUF} set={setNfeItemModal} minDigits={2} maxDigits={4} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. IBS UF DIF." name="NFI_ALIQIBSUFDIF" value={nfeItemModal.NFI_ALIQIBSUFDIF} set={setNfeItemModal} minDigits={2} maxDigits={4} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. IBS UF RED." name="NFI_ALIQIBSUFRED" value={nfeItemModal.NFI_ALIQIBSUFRED} set={setNfeItemModal} minDigits={2} maxDigits={4} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. IBS UF EFET." name="NFI_ALIQIBSUFEFE" value={nfeItemModal.NFI_ALIQIBSUFEFE} minDigits={2} maxDigits={4} readOnly disabled/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR IBS UF DEV." name="NFI_VALORIBSUFDEV" value={nfeItemModal.NFI_VALORIBSUFDEV} set={setNfeItemModal} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR IBS UF DIF." name="NFI_VALORIBSUFDIF" value={nfeItemModal.NFI_VALORIBSUFDIF} readOnly disabled/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR IBS UF" name="NFI_VALORIBSUF" value={nfeItemModal.NFI_VALORIBSUF} readOnly disabled/>
                        </div>
                        <div className="row g-1 mt-2">
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. CBS" name="NFI_ALIQCBS" value={nfeItemModal.NFI_ALIQCBS} set={setNfeItemModal} minDigits={2} maxDigits={4} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. CBS DIF." name="NFI_ALIQCBSDIF" value={nfeItemModal.NFI_ALIQCBSDIF} set={setNfeItemModal} minDigits={2} maxDigits={4} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. CBS RED." name="NFI_ALIQCBSRED" value={nfeItemModal.NFI_ALIQCBSRED} set={setNfeItemModal} minDigits={2} maxDigits={4} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. CBS EFET." name="NFI_ALIQCBSEFE" value={nfeItemModal.NFI_ALIQCBSEFE} minDigits={2} maxDigits={4} readOnly disabled/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR CBS DEV." name="NFI_VALORCBSDEV" value={nfeItemModal.NFI_VALORCBSDEV} set={setNfeItemModal} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR CBS DIF." name="NFI_VALORCBSDIF" value={nfeItemModal.NFI_VALORCBSDIF} readOnly disabled/>
                        </div>
                        <div className="row g-1 mt-2">
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. IBS CRÉD. PRES." name="NFI_ALIQIBSCREDPRES" value={nfeItemModal.NFI_ALIQIBSCREDPRES} set={setNfeItemModal} minDigits={2} maxDigits={4} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR IBS CRÉD. PRES." name="NFI_VALORIBSCREDPRES" value={nfeItemModal.NFI_VALORIBSCREDPRES} set={setNfeItemModal} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="IBS CRÉD. PRES. SUSP." name="NFI_VALORIBSCREDPRESSUS" value={nfeItemModal.NFI_VALORIBSCREDPRESSUS} set={setNfeItemModal} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. CBS CRÉD. PRES." name="NFI_ALIQCBSCREDPRES" value={nfeItemModal.NFI_ALIQCBSCREDPRES} set={setNfeItemModal} minDigits={2} maxDigits={4} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR CBS CRÉD. PRES." name="NFI_VALORCBSCREDPRES" value={nfeItemModal.NFI_VALORCBSCREDPRES} set={setNfeItemModal} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="CBS CRÉD. PRES. SUSP." name="NFI_VALORCBSCREDPRESSUS" value={nfeItemModal.NFI_VALORCBSCREDPRESSUS} set={setNfeItemModal} readOnly={disableFields} disabled={disableFields}/>
                        </div>
                    </PettTabPanel>
                    <PettTabPanel header="IS">
                        <div className="row g-1">
                            <PettFieldText size="col-lg-2 col-md-3 col-sm-4" label="CLASS. TRIBUTÁRIA IS" name="NFI_CLASSTRIBIS" value={nfeItemModal.NFI_CLASSTRIBIS} set={setNfeItemModal} keyfilter="int" readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="BASE IS" name="NFI_BASEIS" value={nfeItemModal.NFI_BASEIS} readOnly disabled/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. IS" name="NFI_ALIQIS" value={nfeItemModal.NFI_ALIQIS} set={setNfeItemModal} minDigits={2} maxDigits={4} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. IS ESPECÍFICA" name="NFI_ALIQISESP" value={nfeItemModal.NFI_ALIQISESP} set={setNfeItemModal} minDigits={2} maxDigits={4} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR IS" name="NFI_VALORIS" value={nfeItemModal.NFI_VALORIS} readOnly disabled/>
                        </div>
                    </PettTabPanel>
                    <PettTabPanel header={adicoes.length > 0 ? `Importação (${adicoes.length})` : 'Importação'}>
                        <div className="row g-1">
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="BASE CALC." name="NFI_BASEII" value={nfeItemModal.NFI_BASEII} set={setNfeItemModal} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. II" name="NFI_ALIQII" value={nfeItemModal.NFI_ALIQII} set={setNfeItemModal} minDigits={2} maxDigits={2} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR II" name="NFI_VALORII" value={nfeItemModal.NFI_VALORII} set={setNfeItemModal} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR ADUANA" name="NFI_VALORADUANA" value={nfeItemModal.NFI_VALORADUANA} set={setNfeItemModal} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR IOF" name="NFI_VALORIOF" value={nfeItemModal.NFI_VALORIOF} set={setNfeItemModal} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldText size="col-lg-2 col-md-3 col-sm-4" label="NUM. REGISTRO DI" name="NFI_DINUMERO" value={nfeItemModal.NFI_DINUMERO} set={setNfeItemModal} readOnly={disableFields} disabled={disableFields} keyfilter="int"/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR AFRMM" name="NFI_DIVALORAFRMM" value={nfeItemModal.NFI_DIVALORAFRMM} set={setNfeItemModal} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldDate size="col-lg-2 col-md-3 col-sm-4" label="DATA DI" name="NFI_DIDATA" value={nfeItemModal.NFI_DIDATA} set={setNfeItemModal} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldText size="col-lg-2 col-md-3 col-sm-4" label="LOCAL DESEMBARAÇO" name="NFI_DIDESEMBARACOLOCAL" value={nfeItemModal.NFI_DIDESEMBARACOLOCAL} set={setNfeItemModal} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldDate size="col-lg-2 col-md-3 col-sm-4" label="DATA DESEMBARAÇO" name="NFI_DIDESEMBARACODATA" value={nfeItemModal.NFI_DIDESEMBARACODATA} set={setNfeItemModal} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldText size="col-lg-2 col-md-3 col-sm-4" label="UF DESEMBARAÇO" name="NFI_DIDESEMBARACOUF" value={nfeItemModal.NFI_DIDESEMBARACOUF} set={setNfeItemModal} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldDrop size="col-lg-6 col-md-6 col-sm-12" label="VIA DE TRANSPORTE" name="NFI_DITRANSPORTE" value={nfeItemModal.NFI_DITRANSPORTE} set={setNfeItemModal} options={selectViaTransporte} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldDrop size="col-lg-6 col-md-6 col-sm-12" label="INTERMEDIO DI" name="NFI_DIINTERMEDIO" value={nfeItemModal.NFI_DIINTERMEDIO} set={setNfeItemModal} options={selectIntermedio} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldMask size="col-lg-2 col-md-3 col-sm-4" label="CNPJ ADQUIRENTE" name="NFI_DICNPJ" value={nfeItemModal.NFI_DICNPJ} set={setNfeItemModal} mask="99.999.999/9999-99" readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldText size="col-lg-2 col-md-3 col-sm-4" label="UF ADQUIRENTE" name="NFI_DITERCEIROUF" value={nfeItemModal.NFI_DITERCEIROUF} set={setNfeItemModal} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldText size="col-lg-2 col-md-3 col-sm-4" label="CÓD EXPORTADOR" name="NFI_DIEXPORTADORCOD" value={nfeItemModal.NFI_DIEXPORTADORCOD} set={setNfeItemModal} readOnly={disableFields} disabled={disableFields}/>
                        </div>

                        <div className="d-flex align-items-baseline gap-2 mt-3 mb-2">
                            <strong>Adições da DI</strong>
                            <span className="small text-muted">cada adição da declaração em que este produto aparece</span>
                        </div>
                        <PettIf condicional={!itemSalvo}>
                            <PettAlert variant="blue">Salve o item e abra-o de novo para informar as adições da declaração de importação.</PettAlert>
                        </PettIf>
                        <PettIf condicional={itemSalvo}>
                            <PettIf condicional={temDI && adicoes.length === 0}>
                                <PettAlert variant="orange" className="mb-2">Este item tem declaração de importação e nenhuma adição: a SEFAZ exige ao menos uma, e a NF-e não é transmitida assim.</PettAlert>
                            </PettIf>
                            <PettIf condicional={!temDI && adicoes.length > 0}>
                                <PettAlert variant="blue" className="mb-2">As adições só vão para o XML com o número da DI preenchido.</PettAlert>
                            </PettIf>
                            <PettIf condicional={nfeAberta}>
                                <div className="row g-1 mb-1">
                                    <PettFieldText size="col-lg-2 col-md-3 col-4" label="Nº ADIÇÃO" name="NFA_NUMERO" value={adicao.NFA_NUMERO} set={setAdicao} keyfilter="int" length={3}/>
                                    <PettFieldText size="col-lg-2 col-md-3 col-4" label="SEQUÊNCIA" name="NFA_SEQUENCIA" value={adicao.NFA_SEQUENCIA} set={setAdicao} keyfilter="int" length={3}/>
                                    <PettFieldText size="col-lg-4 col-md-6 col-12" label="CÓD. FABRICANTE ESTRANGEIRO" name="NFA_FABRICANTE" value={adicao.NFA_FABRICANTE} set={setAdicao} length={60}/>
                                    <PettFieldMoney size="col-lg-2 col-md-3 col-6" label="DESCONTO" name="NFA_DESCONTODI" value={adicao.NFA_DESCONTODI} set={setAdicao}/>
                                    <PettFieldText size="col-lg-2 col-md-3 col-6" label="DRAWBACK" name="NFA_DRAWBACK" value={adicao.NFA_DRAWBACK} set={setAdicao} keyfilter="int" length={11}/>
                                </div>
                                <div className="d-flex justify-content-end gap-1 mb-2">
                                    <PettButton caption={adicao.NFA_CODIGO ? 'Salvar Adição' : 'Incluir Adição'} icone="checkmark" click={salvarAdicao}/>
                                    <PettButton caption="Excluir" icone="trash_can" click={excluirAdicao} condicional={!!adicao.NFA_CODIGO}/>
                                    <PettButton caption="Nova" icone="plus" click={() => setAdicao(adicaoVazia)} condicional={!!adicao.NFA_CODIGO}/>
                                </div>
                            </PettIf>
                            <PettGrid listagem={adicoes} rowSelect={editarAdicao} emptyMessage="Nenhuma adição informada.">
                                <PettColumn field="NFA_NUMERO" header="Adição" align="right" alignHeader="right"></PettColumn>
                                <PettColumn field="NFA_SEQUENCIA" header="Sequência" align="right" alignHeader="right"></PettColumn>
                                <PettColumn field="NFA_FABRICANTE" header="Cód. Fabricante"></PettColumn>
                                <PettColumn field="NFA_DESCONTODI" header="Desconto" body={(linha) => formatarMoeda(linha, 'NFA_DESCONTODI')} align="right" alignHeader="right"></PettColumn>
                                <PettColumn field="NFA_DRAWBACK" header="Drawback"></PettColumn>
                            </PettGrid>
                        </PettIf>
                    </PettTabPanel>
                    <PettTabPanel header="Exportação">
                        <div className="row g-1">
                            <PettFieldText size="col-lg-2 col-md-3 col-sm-4" length="15" label="EX DRAWBACK" name="NFI_EXDRAWBACK" value={nfeItemModal.NFI_EXDRAWBACK} set={setNfeItemModal} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldText size="col-lg-2 col-md-3 col-sm-4" length="15" label="REGISTRO EXPORTAÇÃO" name="NFI_EXREGISTRO" value={nfeItemModal.NFI_EXREGISTRO} set={setNfeItemModal} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldText size="col-lg-2 col-md-3 col-sm-4" length="15" label="QUANTIDADE EXPORTADA" name="NFI_EXQUANTIDADE" value={nfeItemModal.NFI_EXQUANTIDADE} set={setNfeItemModal} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldText size="col-lg-2 col-md-3 col-sm-4" length="80" label="CHAVE DE ACESSO" name="NFI_EXCHAVEACESSO" value={nfeItemModal.NFI_EXCHAVEACESSO} set={setNfeItemModal} readOnly={disableFields} disabled={disableFields}/>
                        </div>
                    </PettTabPanel>
                    <PettTabPanel header="Informações Adicionais">
                        <div className="row g-1">
                            <PettFieldTextArea size="col-lg-12 col-md-12 col-sm-12" label="INFORMAÇÕES ADICIONAIS" name="NFI_INFOADICIONAL" value={nfeItemModal.NFI_INFOADICIONAL} set={setNfeItemModal} readOnly={disableFields} disabled={disableFields}/>
                        </div>
                    </PettTabPanel>
                    <PettTabPanel header="ICMS Retido">
                        <div className="row g-1">
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="BASE CALC." name="NFI_BASEICMSSTRET" value={nfeItemModal.NFI_BASEICMSSTRET} set={setNfeItemModal} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. ST RETIDO" name="NFI_ALIQICMSSTRET" value={nfeItemModal.NFI_ALIQICMSSTRET} set={setNfeItemModal} minDigits={2} maxDigits={2} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR ST RETIDO" name="NFI_VALORICMSSTRET" value={nfeItemModal.NFI_VALORICMSSTRET} set={setNfeItemModal} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR ICMS SUBSTITUTO" name="NFI_VALORICMSSUBSTITUTO" value={nfeItemModal.NFI_VALORICMSSUBSTITUTO} set={setNfeItemModal} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR ICMS DESONERADO" name="NFI_VALORICMSDESONERADO" value={nfeItemModal.NFI_VALORICMSDESONERADO} set={setNfeItemModal} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldDrop size="col-lg-6 col-md-6 col-sm-12" label="MOTIVO DESONERACAO" name="NFI_DESONERACAO" value={nfeItemModal.NFI_DESONERACAO} set={setNfeItemModal} options={selectDesoneracao} readOnly={disableFields} disabled={disableFields}/>
                        </div>
                    </PettTabPanel>
                </PettTab>

                <PettModal.Footer>
                    <div className="w-100 d-flex justify-content-end">
                        <PettIf condicional={nfeAberta}>
                            <PettButton caption="Salvar" icone="checkmark" click={() => salvar()}  className="me-1"/>
                            <PettButton caption="Cancelar" icone="cancel" click={hCancelar}  className="me-1"/>
                            <PettIf condicional={nfeItemModal.NFI_CODIGO!==""}>
                                <PettButton caption="Excluir Item" icone="minus" click={hExcluir}  className="ms-auto"/>
                            </PettIf>
                        </PettIf>
                        <PettIf condicional={!nfeAberta}>
                            <PettButton caption="Fechar" icone="cancel" click={hCancelar} />
                        </PettIf>
                    </div>
                </PettModal.Footer>

            </PettModal>
            <AlmoxarifadosLoc showModal={showAlmoxarifadosLoc} onCloseModal={(data) => { selecionar(data, setNfeItemModal, mapaAlmoxarifados); setShowAlmoxarifadosLoc(false); }}/>
            <BeneficiosLoc showModal={showBeneficiosLoc} onCloseModal={(data) => { selecionar(data, setNfeItemModal, mapaBeneficios); setShowBeneficiosLoc(false); }}/>
            <CidadesLoc showModal={showCidadesLoc} onCloseModal={(data) => { selecionar(data, setNfeItemModal, mapaCidades); setShowCidadesLoc(false); }}/>
            <ClassFiscalLoc showModal={showClassFiscalLoc} onCloseModal={(data) => { selecionar(data, setNfeItemModal, mapaClassFiscal); setShowClassFiscalLoc(false); }}/>
            <IcmsLoc showModal={showIcmsLoc} onCloseModal={(data) => { selecionar(data, setNfeItemModal, mapaIcms); setShowIcmsLoc(false); }}/>
            <IpiLoc showModal={showIpiLoc} onCloseModal={(data) => { selecionar(data, setNfeItemModal, mapaIpi); setShowIpiLoc(false); }}/>
            <IssLoc showModal={showIssLoc} onCloseModal={(data) => { selecionar(data, setNfeItemModal, mapaIss); setShowIssLoc(false); }}/>
            <NaturezasLoc showModal={showNaturezasLoc} onCloseModal={(data) => { selecionar(data, setNfeItemModal, mapaNaturezas); setShowNaturezasLoc(false); }}/>
            <PaisesLoc showModal={showPaisesLoc} onCloseModal={(data) => { selecionar(data, setNfeItemModal, mapaPaises); setShowPaisesLoc(false); }}/>
            <PisCofinsLoc showModal={showPisLoc} onCloseModal={(data) => { selecionar(data, setNfeItemModal, mapaPis); setShowPisLoc(false); }}/>
            <PisCofinsLoc showModal={showCofinsLoc} onCloseModal={(data) => { selecionar(data, setNfeItemModal, mapaCofins); setShowCofinsLoc(false); }}/>
            <ProdutosLoc showModal={showProdutosLoc} onCloseModal={produtosLocClose}/>
            <PettIf condicional={showRegrasFiscaisLoc}>
                <RegrasFiscaisLoc showModal={showRegrasFiscaisLoc} onCloseModal={regrasFiscaisLocClose}/>
            </PettIf>
        </PettIf>
    </>
}

export default NfesItens;
