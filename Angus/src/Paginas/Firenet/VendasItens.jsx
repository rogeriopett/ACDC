//Atualizacoes:
//2026.11.30 - Abas IBS/CBS e IS (reforma tributaria), como no FormVendasItens do Firenet; ao trocar o produto, aplica a regra fiscal dele (op regrafiscal); imports na ordem padrao.
//2026.11.30 - Botao "Aplicar outra regra fiscal" na aba IBS/CBS (RegrasFiscaisLoc + op regrafiscal com RGF_CODIGO).
//2026.12.07 - Valor unitario do produto pela tabela de preco da capa (VED_TABELAPRECO, que vem do cliente: V = preco de venda, 1 a 6 = tabelas).
//2026.12.09 - Topo no layout do item da NF-e: duas colunas (blocos Produto e Fiscal e pedido do cliente a esquerda, Quantidade e valores a
//             direita, com o total do item destacado; ItensModal.css) e o titulo "Item n do pedido x" / "Incluir item no pedido x".
//             O LOTE e um campo de texto (abria o localizador de cidades).
//2026.12.09 - Escolher o produto nao apaga mais o almoxarifado (o mapa copiava o PRO_ALMOXARIFADO, que nao existe) e o item novo vem
//             com o almoxarifado padrao (PAR_ALMOXARIFADOPADRAO e descricao, op parametros), no lugar do '1' fixo.
//2026.12.09 - Item novo com quantidade 1,000 (o padrao era o texto '1', que o PettFieldFloat mostrava como 0,001).
import { useContext, useEffect, useRef, useState } from 'react';

import { PettButton } from 'pett-componentes';
import { PettFieldDate } from 'pett-componentes';
import { PettFieldDrop } from 'pett-componentes';
import { PettFieldFloat } from 'pett-componentes';
import { PettFieldLoc } from 'pett-componentes';
import { PettFieldMask } from 'pett-componentes';
import { PettFieldMoney } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettFieldTextArea } from 'pett-componentes';
import { PettIf } from 'pett-componentes';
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
import { tratarCatch } from '../../Funcoes';
import './ItensModal.css';

const mapaAlmoxarifados = { VEI_ALMOXARIFADO: 'ALM_CODIGO', ALM_DESCRICAO: 'ALM_DESCRICAO' };
const mapaBeneficios    = { VEI_BENEFICIO: 'BEN_CODIGO' };
const mapaCidades       = { VEI_CIDADEISS: 'CID_CODIGO' };
const mapaClassFiscal   = { VEI_CLASSFISCAL: 'CLF_CODIGO', CLF_DESCRICAO: 'CLF_DESCRICAO', VEI_EXCECAO: 'CLF_EXCECAO' };
const mapaIcms          = { VEI_CSTICMS: 'ICM_CODIGO', ICM_DESCRICAO: 'ICM_DESCRICAO' };
const mapaIpi           = { VEI_CSTIPI: 'IPI_CODIGO', IPI_DESCRICAO: 'IPI_DESCRICAO' };
const mapaIss           = { VEI_TIPOISS: 'ISS_CODIGO', ISS_DESCRICAO: 'ISS_DESCRICAO' };
const mapaNaturezas     = { VEI_CFOP: 'NAT_CODIGO', NAT_DESCRICAO: 'NAT_DESCRICAO' };
const mapaPaises        = { VEI_PAISISS: 'PAI_CODIGO' };
const mapaPis           = { VEI_CSTPIS: 'PIS_CODIGO', PIS_DESCRICAO: 'PIS_DESCRICAO' };
const mapaCofins        = { VEI_CSTCOFINS: 'PIS_CODIGO', PIS_DESCRICAO1: 'PIS_DESCRICAO' };
const mapaProdutos      = { 
    VEI_ALIQCOFINS: 'PRO_ALIQCOFINS',
    VEI_ALIQCOFINSST: 'PRO_ALIQCOFINSST',
    VEI_ALIQFCP: 'PRO_ALIQFCP',
    VEI_ALIQFCPST: 'PRO_ALIQFCPST',
    VEI_ALIQICMS: 'PRO_ALIQICMS',
    VEI_ALIQICMSADICST: 'PRO_ALIQICMSADICST',
    VEI_ALIQICMSRED: 'PRO_ALIQICMSRED',
    VEI_ALIQICMSST: 'PRO_ALIQICMSST',
    VEI_ALIQICMSINTER: 'PRO_ALIQICMSINTER',
    VEI_ALIQICMSINTERPART: 'PRO_ALIQICMSINTERPART',
    VEI_ALIQIPI: 'PRO_ALIQIPI',
    VEI_ALIQISS: 'PRO_ALIQISS',
    VEI_ALIQPIS: 'PRO_ALIQPIS',
    VEI_ALIQPISST: 'PRO_ALIQPISST',
    VEI_CEST: 'PRO_CEST',
    VEI_CLASSFISCAL: 'PRO_CLASSFISCAL',
    VEI_CODIGOBARRAS: 'PRO_CODIGOBARRAS',
    VEI_CODIGOFAB: 'PRO_CODIGOFAB',
    VEI_COMPOEBASEICMS: 'PRO_COMPOEBASEICMS',
    VEI_COMPOEBASEICMSST: 'PRO_COMPOEBASEICMSST',
    VEI_CONVERSAO: 'PRO_CONVERSAO',
    VEI_CSTCOFINS: 'PRO_CSTCOFINS',
    VEI_CSTICMS: 'PRO_CSTICMS',
    VEI_CSTIPI: 'PRO_CSTIPI',
    VEI_CSTPIS: 'PRO_CSTPIS',
    VEI_DESCMAX: 'PRO_DESCMAX',
    VEI_DESCRICAO: 'PRO_NOME',
    VEI_ENQUADRAMENTOIPI: 'PRO_ENQUADRAMENTOIPI',
    VEI_EXCECAO: 'PRO_EXCECAO',
    VEI_FCI: 'PRO_FCI',
    VEI_INCENTIVOISS: 'PRO_INCENTIVOISS',
    VEI_INDICADORISS: 'PRO_INDICADORISS',
    VEI_INFOADICIONAL: 'PRO_OBSERVACOES',
    VEI_LOCALIZACAO: 'PRO_LOCALIZACAO',
    VEI_MODICMS: 'PRO_MODICMS',
    VEI_MODICMSST: 'PRO_MODICMSST',
    VEI_ORIGEM: 'PRO_ORIGEM',
    VEI_PESO: 'PRO_PESO',
    VEI_PRECOCUSTO: 'PRO_PRECOCUSTO',
    VEI_PRODUTO: 'PRO_CODIGO',
    VEI_PRODUTOREAL: 'PRO_PRODUTOREAL',
    VEI_TIPO: 'PRO_TIPO',
    VEI_TIPOISS: 'PRO_TIPOISS',
    VEI_UNIDADE: 'PRO_UNIDADE',
    VEI_VALORUNIT: 'PRO_PRECOVENDA',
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
    VEI_ALIQCOFINS: '0',
    VEI_ALIQCOFINSST: '0',
    VEI_ALIQFCP: '0',
    VEI_ALIQFCPST: '0',
    VEI_ALIQICMS: '0',
    VEI_ALIQICMSADICST: '0',
    VEI_ALIQICMSINTER: '0',
    VEI_ALIQICMSINTERPART: '0',
    VEI_ALIQICMSRED: '0',
    VEI_ALIQICMSST: '0',
    VEI_ALIQICMSSTRET: '0',
    VEI_ALIQII: '0',
    VEI_ALIQIPI: '0',
    VEI_ALIQISS: '0',
    VEI_ALIQPIS: '0',
    VEI_ALIQPISST: '0',
    VEI_ALMOXARIFADO: '',
    VEI_BASECOFINS: '0',
    VEI_BASECOFINSST: '0',
    VEI_BASEICMS: '0',
    VEI_BASEICMSRED: '0',
    VEI_BASEICMSST: '0',
    VEI_BASEICMSSTRET: '0',
    VEI_BASEII: '0',
    VEI_BASEIPI: '0',
    VEI_BASEISS: '0',
    VEI_BASEPIS: '0',
    VEI_BASEPISST: '0',
    VEI_BENEFICIO: '',
    VEI_CEST: '',
    VEI_CFOP: '',
    VEI_CIDADEISS: '',
    VEI_CLASSFISCAL: '',
    VEI_CODIGO: '',
    VEI_CODIGOBARRAS: '',
    VEI_CODIGOFAB: '',
    VEI_COMISSAO: '',
    VEI_COMPLEMENTO: '',
    VEI_COMPOEBASEICMS: 'N',
    VEI_COMPOEBASEICMSST: 'N',
    VEI_COMPOETOTAL: 'S',
    VEI_CONVERSAO: '',
    VEI_CSTCOFINS: '',
    VEI_CSTICMS: '',
    VEI_CSTIPI: '',
    VEI_CSTPIS: '',
    VEI_DESCMAX: '',
    VEI_DESCPORC: '0',
    VEI_DESCRICAO: '',
    VEI_DESCVALOR: '0',
    VEI_DESONERACAO: '',
    VEI_DICNPJ: '',
    VEI_DIDATA: '',
    VEI_DIDESEMBARACODATA: '',
    VEI_DIDESEMBARACOLOCAL: '',
    VEI_DIDESEMBARACOUF: '',
    VEI_DIEXPORTADORCOD: '',
    VEI_DIINTERMEDIO: '',
    VEI_DINUMERO: '',
    VEI_DITERCEIROUF: '',
    VEI_DITRANSPORTE: '',
    VEI_DIVALORAFRMM: '0',
    VEI_ENQUADRAMENTOIPI: '',
    VEI_EXCECAO: '0',
    VEI_EXCHAVEACESSO: '',
    VEI_EXDRAWBACK: '',
    VEI_EXQUANTIDADE: '',
    VEI_EXREGISTRO: '',
    VEI_FCI: '',
    VEI_INCENTIVOISS: 'N',
    VEI_INDICADORISS: '',
    VEI_INFOADICIONAL: '',
    VEI_LOCALIZACAO: '',
    VEI_LOTE: '',
    VEI_LUCROPORC: '0',
    VEI_LUCROVALOR: '0',
    VEI_MODICMS: '',
    VEI_MODICMSST: '',
    VEI_ORIGEM: '',
    VEI_PAISISS: '',
    VEI_PEDIDOCLIENTE: '',
    VEI_PEDIDOCLIENTEITEM: '',
    VEI_PESO: '0',
    VEI_PESOTOTAL: '0',
    VEI_PRECOCUSTO: '0',
    VEI_PRECOCUSTOTOTAL: '0',
    VEI_PROCESSOISS: '',
    VEI_PRODUTO: '',
    VEI_PRODUTOREAL: '',
    VEI_QUANTIDADE: 1,   // numero: texto o PettFieldFloat le como digitos (com 3 casas, '1' vira 0,001)
    VEI_QUANTIDADETROCA: '0',
    VEI_SEQUENCIA: '',
    VEI_SERVICOISS: '',
    VEI_SOMACOFINSST: 'N',
    VEI_SOMAPISST: 'N',
    VEI_TIPO: '',
    VEI_TIPOISS: '',
    VEI_UNIDADE: '',
    VEI_VALORACESSORIAS: '0',
    VEI_VALORADUANA: '0',
    VEI_VALORCOFINS: '0',
    VEI_VALORCOFINSST: '0',
    VEI_VALORCOMISSAO: '0',
    VEI_VALORFCP: '0',
    VEI_VALORFCPST: '0',
    VEI_VALORFRETE: '0',
    VEI_VALORICMS: '0',
    VEI_VALORICMSCREDSN: '0',
    VEI_VALORICMSDESONERADO: '0',
    VEI_VALORICMSST: '0',
    VEI_VALORICMSSTRET: '0',
    VEI_VALORICMSSUBSTITUTO: '0',
    VEI_VALORICMSUFDEST: '0',
    VEI_VALORICMSUFREMET: '0',
    VEI_VALORII: '0',
    VEI_VALORIOF: '0',
    VEI_VALORIPI: '0',
    VEI_VALORISS: '0',
    VEI_VALORISSDEDUCAO: '0',
    VEI_VALORISSDESCCOND: '0',
    VEI_VALORISSDESCINCOND: '0',
    VEI_VALORISSOUTROS: '0',
    VEI_VALORISSRETENCAO: '0',
    VEI_VALORPIS: '0',
    VEI_VALORPISST: '0',
    VEI_VALORSEGURO: '0',
    VEI_VALORTOTAL: '0',
    VEI_VALORTOTALBRUTO: '0',
    VEI_VALORTRIBUTOS: '0',
    VEI_VALORTRIBUTOSEST: '0',
    VEI_VALORTRIBUTOSFED: '0',
    VEI_VALORTRIBUTOSIMP: '0',
    VEI_VALORTRIBUTOSMUN: '0',
    VEI_VALORUNIT: '0',
    VEI_VENDA: '',
    // reforma tributaria (IBS/CBS/IS).
    VEI_ALIQCBS: '0',
    VEI_ALIQCBSCREDPRES: '0',
    VEI_ALIQCBSDIF: '0',
    VEI_ALIQCBSEFE: '0',
    VEI_ALIQCBSRED: '0',
    VEI_ALIQIBSCREDPRES: '0',
    VEI_ALIQIBSMUN: '0',
    VEI_ALIQIBSMUNDIF: '0',
    VEI_ALIQIBSMUNEFE: '0',
    VEI_ALIQIBSMUNRED: '0',
    VEI_ALIQIBSUF: '0',
    VEI_ALIQIBSUFDIF: '0',
    VEI_ALIQIBSUFEFE: '0',
    VEI_ALIQIBSUFRED: '0',
    VEI_ALIQIS: '0',
    VEI_ALIQISESP: '0',
    VEI_BASEIBSCBS: '0',
    VEI_BASEIS: '0',
    VEI_CBSCREDITOPRES: '',
    VEI_CLASSTRIBIBSCBS: '',
    VEI_CLASSTRIBIS: '',
    VEI_DFEREF: '',
    VEI_DFEREFITEM: '',
    VEI_IBSCREDITOPRES: '',
    VEI_VALORCBS: '0',
    VEI_VALORCBSCREDPRES: '0',
    VEI_VALORCBSCREDPRESSUS: '0',
    VEI_VALORCBSDEV: '0',
    VEI_VALORCBSDIF: '0',
    VEI_VALORIBS: '0',
    VEI_VALORIBSCREDPRES: '0',
    VEI_VALORIBSCREDPRESSUS: '0',
    VEI_VALORIBSMUN: '0',
    VEI_VALORIBSMUNDEV: '0',
    VEI_VALORIBSMUNDIF: '0',
    VEI_VALORIBSUF: '0',
    VEI_VALORIBSUFDEV: '0',
    VEI_VALORIBSUFDIF: '0',
    VEI_VALORIS: '0',
};

// Campos enviados ao salvar.
const transformarDados = (dados) => ({
    VED_CODIGO: dados.VEI_VENDA || '',
    VEI_ALIQCOFINS: dados.VEI_ALIQCOFINS || '',
    VEI_ALIQCOFINSST: dados.VEI_ALIQCOFINSST || '',
    VEI_ALIQFCP: dados.VEI_ALIQFCP || '',
    VEI_ALIQFCPST: dados.VEI_ALIQFCPST || '',
    VEI_ALIQICMS: dados.VEI_ALIQICMS || '',
    VEI_ALIQICMSADICST: dados.VEI_ALIQICMSADICST || '',
    VEI_ALIQICMSINTER: dados.VEI_ALIQICMSINTER || '',
    VEI_ALIQICMSINTERPART: dados.VEI_ALIQICMSINTERPART || '',
    VEI_ALIQICMSRED: dados.VEI_ALIQICMSRED || '',
    VEI_ALIQICMSST: dados.VEI_ALIQICMSST || '',
    VEI_ALIQICMSSTRET: dados.VEI_ALIQICMSSTRET || '',
    VEI_ALIQII: dados.VEI_ALIQII || '',
    VEI_ALIQIPI: dados.VEI_ALIQIPI || '',
    VEI_ALIQISS: dados.VEI_ALIQISS || '',
    VEI_ALIQPIS: dados.VEI_ALIQPIS || '',
    VEI_ALIQPISST: dados.VEI_ALIQPISST || '',
    VEI_ALMOXARIFADO: dados.VEI_ALMOXARIFADO || '',
    VEI_BASECOFINS: dados.VEI_BASECOFINS || '',
    VEI_BASECOFINSST: dados.VEI_BASECOFINSST || '',
    VEI_BASEICMS: dados.VEI_BASEICMS || '',
    VEI_BASEICMSRED: dados.VEI_BASEICMSRED || '',
    VEI_BASEICMSST: dados.VEI_BASEICMSST || '',
    VEI_BASEICMSSTRET: dados.VEI_BASEICMSSTRET || '',
    VEI_BASEII: dados.VEI_BASEII || '',
    VEI_BASEIPI: dados.VEI_BASEIPI || '',
    VEI_BASEISS: dados.VEI_BASEISS || '',
    VEI_BASEPIS: dados.VEI_BASEPIS || '',
    VEI_BASEPISST: dados.VEI_BASEPISST || '',
    VEI_BENEFICIO: dados.VEI_BENEFICIO || '',
    VEI_CEST: dados.VEI_CEST || '',
    VEI_CFOP: dados.VEI_CFOP || '',
    VEI_CIDADEISS: dados.VEI_CIDADEISS || '',
    VEI_CLASSFISCAL: dados.VEI_CLASSFISCAL || '',
    VEI_CODIGO: dados.VEI_CODIGO || '',
    VEI_CODIGOBARRAS: dados.VEI_CODIGOBARRAS || '',
    VEI_CODIGOFAB: dados.VEI_CODIGOFAB || '',
    VEI_COMISSAO: dados.VEI_COMISSAO || '',
    VEI_COMPLEMENTO: dados.VEI_COMPLEMENTO || '',
    VEI_COMPOEBASEICMS: dados.VEI_COMPOEBASEICMS || '',
    VEI_COMPOEBASEICMSST: dados.VEI_COMPOEBASEICMSST || '',
    VEI_COMPOETOTAL: dados.VEI_COMPOETOTAL || '',
    VEI_CONVERSAO: dados.VEI_CONVERSAO || '',
    VEI_CSTCOFINS: dados.VEI_CSTCOFINS || '',
    VEI_CSTICMS: dados.VEI_CSTICMS || '',
    VEI_CSTIPI: dados.VEI_CSTIPI || '',
    VEI_CSTPIS: dados.VEI_CSTPIS || '',
    VEI_DESCMAX: dados.VEI_DESCMAX || '',
    VEI_DESCPORC: dados.VEI_DESCPORC || '',
    VEI_DESCRICAO: dados.VEI_DESCRICAO || '',
    VEI_DESCVALOR: dados.VEI_DESCVALOR || '',
    VEI_DESONERACAO: dados.VEI_DESONERACAO || '',
    VEI_DICNPJ: dados.VEI_DICNPJ || '',
    VEI_DIDATA: dados.VEI_DIDATA || '',
    VEI_DIDESEMBARACODATA: dados.VEI_DIDESEMBARACODATA || '',
    VEI_DIDESEMBARACOLOCAL: dados.VEI_DIDESEMBARACOLOCAL || '',
    VEI_DIDESEMBARACOUF: dados.VEI_DIDESEMBARACOUF || '',
    VEI_DIEXPORTADORCOD: dados.VEI_DIEXPORTADORCOD || '',
    VEI_DIINTERMEDIO: dados.VEI_DIINTERMEDIO || '',
    VEI_DINUMERO: dados.VEI_DINUMERO || '',
    VEI_DITERCEIROUF: dados.VEI_DITERCEIROUF || '',
    VEI_DITRANSPORTE: dados.VEI_DITRANSPORTE || '',
    VEI_DIVALORAFRMM: dados.VEI_DIVALORAFRMM || '',
    VEI_ENQUADRAMENTOIPI: dados.VEI_ENQUADRAMENTOIPI || '',
    VEI_EXCECAO: dados.VEI_EXCECAO || '',
    VEI_EXCHAVEACESSO: dados.VEI_EXCHAVEACESSO || '',
    VEI_EXDRAWBACK: dados.VEI_EXDRAWBACK || '',
    VEI_EXQUANTIDADE: dados.VEI_EXQUANTIDADE || '',
    VEI_EXREGISTRO: dados.VEI_EXREGISTRO || '',
    VEI_FCI: dados.VEI_FCI || '',
    VEI_INCENTIVOISS: dados.VEI_INCENTIVOISS || '',
    VEI_INDICADORISS: dados.VEI_INDICADORISS || '',
    VEI_INFOADICIONAL: dados.VEI_INFOADICIONAL || '',
    VEI_LOCALIZACAO: dados.VEI_LOCALIZACAO || '',
    VEI_LOTE: dados.VEI_LOTE || '',
    VEI_LUCROPORC: dados.VEI_LUCROPORC || '',
    VEI_LUCROVALOR: dados.VEI_LUCROVALOR || '',
    VEI_MODICMS: dados.VEI_MODICMS || '',
    VEI_MODICMSST: dados.VEI_MODICMSST || '',
    VEI_ORIGEM: dados.VEI_ORIGEM || '',
    VEI_PAISISS: dados.VEI_PAISISS || '',
    VEI_PEDIDOCLIENTE: dados.VEI_PEDIDOCLIENTE || '',
    VEI_PEDIDOCLIENTEITEM: dados.VEI_PEDIDOCLIENTEITEM || '',
    VEI_PESO: dados.VEI_PESO || '',
    VEI_PESOTOTAL: dados.VEI_PESOTOTAL || '',
    VEI_PRECOCUSTO: dados.VEI_PRECOCUSTO || '',
    VEI_PRECOCUSTOTOTAL: dados.VEI_PRECOCUSTOTOTAL || '',
    VEI_PROCESSOISS: dados.VEI_PROCESSOISS || '',
    VEI_PRODUTO: dados.VEI_PRODUTO || '',
    VEI_PRODUTOREAL: dados.VEI_PRODUTOREAL || '',
    VEI_QUANTIDADE: dados.VEI_QUANTIDADE || '',
    VEI_QUANTIDADETROCA: dados.VEI_QUANTIDADETROCA || '',
    VEI_SERVICOISS: dados.VEI_SERVICOISS || '',
    VEI_SOMACOFINSST: dados.VEI_SOMACOFINSST || '',
    VEI_SOMAPISST: dados.VEI_SOMAPISST || '',
    VEI_TIPO: dados.VEI_TIPO || '',
    VEI_TIPOISS: dados.VEI_TIPOISS || '',
    VEI_UNIDADE: dados.VEI_UNIDADE || '',
    VEI_VALORACESSORIAS: dados.VEI_VALORACESSORIAS || '',
    VEI_VALORADUANA: dados.VEI_VALORADUANA || '',
    VEI_VALORCOFINS: dados.VEI_VALORCOFINS || '',
    VEI_VALORCOFINSST: dados.VEI_VALORCOFINSST || '',
    VEI_VALORCOMISSAO: dados.VEI_VALORCOMISSAO || '',
    VEI_VALORFCP: dados.VEI_VALORFCP || '',
    VEI_VALORFCPST: dados.VEI_VALORFCPST || '',
    VEI_VALORFRETE: dados.VEI_VALORFRETE || '',
    VEI_VALORICMS: dados.VEI_VALORICMS || '',
    VEI_VALORICMSCREDSN: dados.VEI_VALORICMSCREDSN || '',
    VEI_VALORICMSDESONERADO: dados.VEI_VALORICMSDESONERADO || '',
    VEI_VALORICMSST: dados.VEI_VALORICMSST || '',
    VEI_VALORICMSSTRET: dados.VEI_VALORICMSSTRET || '',
    VEI_VALORICMSSUBSTITUTO: dados.VEI_VALORICMSSUBSTITUTO || '',
    VEI_VALORICMSUFDEST: dados.VEI_VALORICMSUFDEST || '',
    VEI_VALORICMSUFREMET: dados.VEI_VALORICMSUFREMET || '',
    VEI_VALORII: dados.VEI_VALORII || '',
    VEI_VALORIOF: dados.VEI_VALORIOF || '',
    VEI_VALORIPI: dados.VEI_VALORIPI || '',
    VEI_VALORISS: dados.VEI_VALORISS || '',
    VEI_VALORISSDEDUCAO: dados.VEI_VALORISSDEDUCAO || '',
    VEI_VALORISSDESCCOND: dados.VEI_VALORISSDESCCOND || '',
    VEI_VALORISSDESCINCOND: dados.VEI_VALORISSDESCINCOND || '',
    VEI_VALORISSOUTROS: dados.VEI_VALORISSOUTROS || '',
    VEI_VALORISSRETENCAO: dados.VEI_VALORISSRETENCAO || '',
    VEI_VALORPIS: dados.VEI_VALORPIS || '',
    VEI_VALORPISST: dados.VEI_VALORPISST || '',
    VEI_VALORSEGURO: dados.VEI_VALORSEGURO || '',
    VEI_VALORTOTAL: dados.VEI_VALORTOTAL || '',
    VEI_VALORTOTALBRUTO: dados.VEI_VALORTOTALBRUTO || '',
    VEI_VALORTRIBUTOS: dados.VEI_VALORTRIBUTOS || '',
    VEI_VALORTRIBUTOSEST: dados.VEI_VALORTRIBUTOSEST || '',
    VEI_VALORTRIBUTOSFED: dados.VEI_VALORTRIBUTOSFED || '',
    VEI_VALORTRIBUTOSIMP: dados.VEI_VALORTRIBUTOSIMP || '',
    VEI_VALORTRIBUTOSMUN: dados.VEI_VALORTRIBUTOSMUN || '',
    VEI_VALORUNIT: dados.VEI_VALORUNIT || '',
    VEI_VENDA: dados.VEI_VENDA || '',
    // reforma tributaria: so os campos digitados (base, aliquotas efetivas e valores sao calculados no Phill).
    VEI_ALIQCBS: dados.VEI_ALIQCBS || '',
    VEI_ALIQCBSCREDPRES: dados.VEI_ALIQCBSCREDPRES || '',
    VEI_ALIQCBSDIF: dados.VEI_ALIQCBSDIF || '',
    VEI_ALIQCBSRED: dados.VEI_ALIQCBSRED || '',
    VEI_ALIQIBSCREDPRES: dados.VEI_ALIQIBSCREDPRES || '',
    VEI_ALIQIBSMUN: dados.VEI_ALIQIBSMUN || '',
    VEI_ALIQIBSMUNDIF: dados.VEI_ALIQIBSMUNDIF || '',
    VEI_ALIQIBSMUNRED: dados.VEI_ALIQIBSMUNRED || '',
    VEI_ALIQIBSUF: dados.VEI_ALIQIBSUF || '',
    VEI_ALIQIBSUFDIF: dados.VEI_ALIQIBSUFDIF || '',
    VEI_ALIQIBSUFRED: dados.VEI_ALIQIBSUFRED || '',
    VEI_ALIQIS: dados.VEI_ALIQIS || '',
    VEI_ALIQISESP: dados.VEI_ALIQISESP || '',
    VEI_CBSCREDITOPRES: dados.VEI_CBSCREDITOPRES ?? '',
    VEI_CLASSTRIBIBSCBS: dados.VEI_CLASSTRIBIBSCBS || '',
    VEI_CLASSTRIBIS: dados.VEI_CLASSTRIBIS || '',
    VEI_DFEREF: dados.VEI_DFEREF || '',
    VEI_DFEREFITEM: dados.VEI_DFEREFITEM ?? '',
    VEI_IBSCREDITOPRES: dados.VEI_IBSCREDITOPRES ?? '',
    VEI_VALORCBSCREDPRES: dados.VEI_VALORCBSCREDPRES || '',
    VEI_VALORCBSCREDPRESSUS: dados.VEI_VALORCBSCREDPRESSUS || '',
    VEI_VALORCBSDEV: dados.VEI_VALORCBSDEV || '',
    VEI_VALORIBSCREDPRES: dados.VEI_VALORIBSCREDPRES || '',
    VEI_VALORIBSCREDPRESSUS: dados.VEI_VALORIBSCREDPRESSUS || '',
    VEI_VALORIBSMUNDEV: dados.VEI_VALORIBSMUNDEV || '',
    VEI_VALORIBSUFDEV: dados.VEI_VALORIBSUFDEV || '',
});

function VendasItens(props) {
    const { venda, item, showModal, onCloseModal } = props;
    const { localizar, selecionar } = useLocalizar();
    const {
        disableFields,
        editar,
        excluir,
        inserir,
        registro: vendaItemModal,
        salvar,
        setRegistro: setVendaItemModal,
        visualizar,
    } = useTabela('firenet/vendas', vazio, ['VED_CODIGO', 'VEI_CODIGO'], 'VEI_DESCRICAO', transformarDados, null, {
        ops: { visualizar: 'visualizarItem', inserir: 'inserirItem', atualizar: 'atualizarItem', excluir: 'excluirItem' },
        aoSalvar: onCloseModal, //devolve a venda atualizada para a tela de vendas.
    });

    const { logout, empresaSelecionada } = useContext(AuthContext);
    // produto cuja regra fiscal ja esta no item: so reaplica a regra quando o produto muda (como no Firenet).
    const produtoRegra = useRef('');

    const [ showRegrasFiscaisLoc, setShowRegrasFiscaisLoc ] = useState(false);

    // Campos da reforma tributaria pela regra fiscal (op regrafiscal do Phill): a do produto ou, com regra, a escolhida no botao.
    async function buscarRegraFiscal(campos) {
        const formData = new FormData();
        formData.set('op','regrafiscal');
        formData.set('empresa',empresaSelecionada.value);
        formData.set('VED_CODIGO',venda.VED_CODIGO);
        for (const campo in campos) formData.set(campo, campos[campo]);
        try {
            const response = await Api.post('firenet/vendas',formData);
            if (response.data.erro==='S') throw response;
            setVendaItemModal(prev => ({ ...prev, ...response.data.msg }));
        } catch (error) {
            tratarCatch('VendasItens regrafiscal',error,logout);
        }
    }

    // regra do produto: so quando o produto muda (como no Firenet).
    function aplicarRegraFiscal(produto) {
        const codigo = String(produto ?? '');
        if (codigo==='' || codigo===produtoRegra.current) return;
        produtoRegra.current = codigo;
        buscarRegraFiscal({ PRO_CODIGO: codigo });
    }

    // "Aplicar outra regra fiscal": so CBS, reducoes e classificacoes (PngBitBtn1Click do Firenet).
    function regrasFiscaisLocClose(data) {
        setShowRegrasFiscaisLoc(false);
        if (data.LOC===true) buscarRegraFiscal({ RGF_CODIGO: data.RGF_CODIGO });
    }

    // tabela de preco da capa (VED_TABELAPRECO, copiada do cliente pelo Phill): V = preco de venda, 1 a 6 = tabelas 1 a 6 do produto.
    const tabelaPreco = String(venda?.VED_TABELAPRECO ?? '').trim();
    const campoPreco = ['1','2','3','4','5','6'].includes(tabelaPreco) ? 'PRO_PRECO' + tabelaPreco : 'PRO_PRECOVENDA';
    const mapaProdutosCliente = { ...mapaProdutos, VEI_VALORUNIT: campoPreco };

    async function produtoBlur(e) {
        const codigo = e.target.value;
        await localizar(PRODUTOS, codigo, setVendaItemModal, mapaProdutosCliente);
        aplicarRegraFiscal(codigo);
    }

    function produtosLocClose(data) {
        selecionar(data, setVendaItemModal, mapaProdutosCliente);
        setShowProdutosLoc(false);
        if (data.LOC===true) aplicarRegraFiscal(data.PRO_CODIGO);
    }

    // Handlers que chamam os métodos do Hook passando contexto local
    const hExcluir  = () => excluir({ ...vendaItemModal, VED_CODIGO: venda.VED_CODIGO }, onCloseModal);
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

    // Ao abrir o modal: item existente é carregado (editável só se a venda estiver em aberto), item novo recebe os padrões da venda.
    useEffect(() => {
        produtoRegra.current = String(item.VEI_PRODUTO ?? '');
        if (item.VEI_CODIGO!=="") {
            const chave = { VED_CODIGO: venda.VED_CODIGO, VEI_CODIGO: item.VEI_CODIGO };
            venda.VED_STATUS==="A" ? editar(chave) : visualizar(chave);
        } else {
            inserir({ VEI_CFOP: venda.VED_CFOP, VEI_VENDA: venda.VED_CODIGO });
            almoxarifadoPadrao();
        }
        //eslint-disable-next-line
    },[item]);

    // item novo: almoxarifado padrao dos parametros (PAR_ALMOXARIFADOPADRAO), como o AfterInsert da TBVendasItens do Firenet.
    async function almoxarifadoPadrao() {
        const formData = new FormData();
        formData.set('op', 'parametros');
        formData.set('empresa', empresaSelecionada.value);
        try {
            const response = await Api.post('firenet/vendas', formData);
            if (response.data.erro === 'S') throw response;
            const p = response.data.msg ?? {};
            setVendaItemModal(prev => (String(prev.VEI_CODIGO ?? '') === '' && !prev.VEI_ALMOXARIFADO)
                ? { ...prev, VEI_ALMOXARIFADO: String(p.PAR_ALMOXARIFADOPADRAO ?? ''), ALM_DESCRICAO: p.ALM_DESCRICAO ?? '' }
                : prev);
        } catch (error) {
            tratarCatch('VendasItens parametros', error, logout);
        }
    }

    const tituloItem = String(vendaItemModal?.VEI_CODIGO ?? '') !== ''
        ? 'Item ' + (vendaItemModal.VEI_SEQUENCIA ?? '') + ' do pedido ' + venda.VED_CODIGO
        : 'Incluir item no pedido ' + venda.VED_CODIGO;

    return <>
        <PettIf condicional={vendaItemModal} >
            <PettModal show={showModal} title={tituloItem} size="xl" fechar={false}>
                <div className="row g-2 mb-3">
                    <div className="col-lg-8 col-12 d-flex flex-column gap-2">
                        <div className="item-bloco">
                            <div className="item-secao">Produto</div>
                            <div className="row g-1 mb-1">
                                <PettFieldLoc size="col-md-3 col-4" label="PRODUTO" name="VEI_PRODUTO" value={vendaItemModal.VEI_PRODUTO} set={setVendaItemModal} onClick={() => setShowProdutosLoc(true)} onBlur={produtoBlur} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldText size="col-md-9 col-8" label="NOME PRODUTO" name="VEI_DESCRICAO" value={vendaItemModal.VEI_DESCRICAO} readOnly disabled/>
                            </div>
                            <div className="row g-1 mb-1">
                                <PettFieldText size="col-12" label="COMPLEMENTO" name="VEI_COMPLEMENTO" value={vendaItemModal.VEI_COMPLEMENTO} set={setVendaItemModal} readOnly={disableFields} disabled={disableFields}/>
                            </div>
                            <div className="row g-1 mb-1">
                                <PettFieldText size="col-md-3 col-6" label="CÓDIGO FAB." name="VEI_CODIGOFAB" value={vendaItemModal.VEI_CODIGOFAB} readOnly disabled/>
                                <PettFieldText size="col-md-3 col-6" label="CÓDIGO BARRAS" name="VEI_CODIGOBARRAS" value={vendaItemModal.VEI_CODIGOBARRAS} readOnly disabled/>
                                <PettFieldText size="col-md-2 col-4" label="UNIDADE" name="VEI_UNIDADE" value={vendaItemModal.VEI_UNIDADE} readOnly disabled/>
                                <PettFieldText size="col-md-2 col-4" label="TIPO" name="VEI_TIPO" value={vendaItemModal.VEI_TIPO} readOnly disabled/>
                                <PettFieldText size="col-md-2 col-4" label="COMPOSTO" name="PRO_COMPOSTO" value={vendaItemModal.PRO_COMPOSTO==='S' ? 'SIM' : vendaItemModal.PRO_COMPOSTO==='N' ? 'NÃO' : vendaItemModal.PRO_COMPOSTO} readOnly disabled/>
                            </div>
                            <div className="row g-1 mb-1">
                                <PettFieldLoc size="col-md-3 col-4" label="ALMOXARIFADO" name="VEI_ALMOXARIFADO" value={vendaItemModal.VEI_ALMOXARIFADO} set={setVendaItemModal} onClick={() => setShowAlmoxarifadosLoc(true)} onBlur={(e) => localizar(ALMOXARIFADOS, e.target.value, setVendaItemModal, mapaAlmoxarifados)} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldText size="col-md-6 col-8" label="DESCRIÇÃO ALMOXARIFADO" name="ALM_DESCRICAO" value={vendaItemModal.ALM_DESCRICAO} readOnly disabled/>
                                <PettFieldText size="col-md-3 col-12" label="ESTOQUE ATUAL" name="PRO_ESTOQUEATUAL" value={vendaItemModal.PRO_ESTOQUEATUAL} readOnly disabled/>
                            </div>
                            <div className="row g-1">
                                <PettFieldText size="col-md-4 col-4" label="LOTE" name="VEI_LOTE" value={vendaItemModal.VEI_LOTE} set={setVendaItemModal} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldFloat size="col-md-4 col-4" label="PESO" name="VEI_PESO" value={vendaItemModal.VEI_PESO} set={setVendaItemModal} minDigits={3} maxDigits={3} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldText size="col-md-4 col-4" label="CÓD. CEST" name="VEI_CEST" value={vendaItemModal.VEI_CEST} set={setVendaItemModal} readOnly={disableFields} disabled={disableFields}/>
                            </div>
                        </div>

                        <div className="item-bloco">
                            <div className="item-secao">Fiscal e pedido do cliente</div>
                            <div className="row g-1 mb-1">
                                <PettFieldLoc size="col-md-3 col-4" label="CFOP" name="VEI_CFOP" value={vendaItemModal.VEI_CFOP} set={setVendaItemModal} onClick={() => setShowNaturezasLoc(true)} onBlur={(e) => localizar(NATUREZAS, e.target.value, setVendaItemModal, mapaNaturezas)} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldText size="col-md-9 col-8" label="DESCRIÇÃO CFOP" name="NAT_DESCRICAO" value={vendaItemModal.NAT_DESCRICAO} readOnly disabled/>
                            </div>
                            <div className="row g-1 mb-1">
                                <PettFieldLoc size="col-md-3 col-4" label="CLASS. FISCAL" name="VEI_CLASSFISCAL" value={vendaItemModal.VEI_CLASSFISCAL} set={setVendaItemModal} onClick={() => setShowClassFiscalLoc(true)} onBlur={(e) => localizar(CLASSFISCAL, e.target.value, setVendaItemModal, mapaClassFiscal)} readOnly={disableFields} disabled={disableFields} mask="99999999"/>
                                <PettFieldText size="col-md-7 col-8" label="DESCRIÇÃO CLASS. FISCAL" name="CLF_DESCRICAO" value={vendaItemModal.CLF_DESCRICAO} readOnly disabled/>
                                <PettFieldText size="col-md-2 col-12" label="EXCEÇÃO" name="VEI_EXCECAO" value={vendaItemModal.VEI_EXCECAO} readOnly disabled/>
                            </div>
                            <div className="row g-1">
                                <PettFieldLoc size="col-md-4 col-12" label="BENEFÍCIO" name="VEI_BENEFICIO" value={vendaItemModal.VEI_BENEFICIO} set={setVendaItemModal} onClick={() => setShowBeneficiosLoc(true)} readOnly disabled={disableFields}/>
                                <PettFieldText size="col-md-4 col-6" label="PEDIDO CLIENTE" name="VEI_PEDIDOCLIENTE" value={vendaItemModal.VEI_PEDIDOCLIENTE} set={setVendaItemModal} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldText size="col-md-4 col-6" label="ITEM PEDIDO CLIENTE" name="VEI_PEDIDOCLIENTEITEM" value={vendaItemModal.VEI_PEDIDOCLIENTEITEM} set={setVendaItemModal} readOnly={disableFields} disabled={disableFields}/>
                            </div>
                        </div>
                    </div>

                    <div className="col-lg-4 col-12">
                        <div className="item-bloco h-100">
                            <div className="item-secao">Quantidade e valores</div>
                            <div className="row g-1 mb-1">
                                <PettFieldFloat size="col-6" label="QUANTIDADE" name="VEI_QUANTIDADE" value={vendaItemModal.VEI_QUANTIDADE} set={setVendaItemModal} minDigits={3} maxDigits={3} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldMoney size="col-6" label="VALOR UNITÁRIO" name="VEI_VALORUNIT" value={vendaItemModal.VEI_VALORUNIT} set={setVendaItemModal} readOnly={disableFields} disabled={disableFields}/>
                            </div>
                            <div className="row g-1 mb-1">
                                <PettFieldFloat size="col-6" label="% DESCONTO" name="VEI_DESCPORC" value={vendaItemModal.VEI_DESCPORC} set={setVendaItemModal} minDigits={2} maxDigits={2} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldMoney size="col-6" label="VALOR DESCONTO" name="VEI_DESCVALOR" value={vendaItemModal.VEI_DESCVALOR} set={setVendaItemModal} readOnly={disableFields} disabled={disableFields}/>
                            </div>
                            <div className="row g-1 mb-1">
                                <PettFieldMoney size="col-6" label="VALOR FRETE" name="VEI_VALORFRETE" value={vendaItemModal.VEI_VALORFRETE} set={setVendaItemModal} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldMoney size="col-6" label="VALOR SEGURO" name="VEI_VALORSEGURO" value={vendaItemModal.VEI_VALORSEGURO} set={setVendaItemModal} readOnly={disableFields} disabled={disableFields}/>
                            </div>
                            <div className="row g-1 mb-1">
                                <PettFieldMoney size="col-6" label="VALOR ACESSÓRIAS" name="VEI_VALORACESSORIAS" value={vendaItemModal.VEI_VALORACESSORIAS} set={setVendaItemModal} readOnly={disableFields} disabled={disableFields}/>
                                <PettFieldMoney size="col-6" label="VALOR COMISSÃO" name="VEI_VALORCOMISSAO" value={vendaItemModal.VEI_VALORCOMISSAO} readOnly disabled/>
                            </div>
                            <div className="row g-1 mb-1">
                                <PettFieldMoney size="col-6" label="TOTAL BRUTO" name="VEI_VALORTOTALBRUTO" value={vendaItemModal.VEI_VALORTOTALBRUTO} readOnly disabled/>
                                <PettFieldMoney size="col-6" label="VALOR TRIBUTOS" name="VEI_VALORTRIBUTOS" value={vendaItemModal.VEI_VALORTRIBUTOS} readOnly disabled/>
                            </div>
                            <div className="row g-1 item-total">
                                <PettFieldMoney size="col-12" label="VALOR TOTAL DO ITEM" name="VEI_VALORTOTAL" value={vendaItemModal.VEI_VALORTOTAL} inputClass="fw-bold" readOnly disabled/>
                            </div>
                        </div>
                    </div>
                </div>

                <PettTab>
                    <PettTabPanel header="ICMS">
                        <div className="row g-1">
                            <PettFieldLoc size="col-lg-2 col-md-2 col-sm-12" label="CST ICMS" name="VEI_CSTICMS" value={vendaItemModal.VEI_CSTICMS} set={setVendaItemModal} onClick={() => setShowIcmsLoc(true)} onBlur={(e) => localizar(ICMS, e.target.value, setVendaItemModal, mapaIcms)} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldText size="col-lg-4 col-md-4 col-sm-12" label="DESCRIÇÃO CST ICMS" name="ICM_DESCRICAO" value={vendaItemModal.ICM_DESCRICAO} readOnly disabled/>                           
                            <PettFieldDrop size="col-lg-6 col-md-6 col-sm-12" label="ORIGEM" name="VEI_ORIGEM" value={vendaItemModal.VEI_ORIGEM} set={setVendaItemModal} options={selectOrigem} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldDrop size="col-lg-6 col-md-6 col-sm-12" label="MODALIDADE" name="VEI_MODICMS" value={vendaItemModal.VEI_MODICMS} set={setVendaItemModal} options={selectModalidade} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldDrop size="col-lg-6 col-md-6 col-sm-12" label="MODALIDADE ST" name="VEI_MODICMSST" value={vendaItemModal.VEI_MODICMSST} set={setVendaItemModal} options={selectModalidadeST} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldDrop size="col-lg-2 col-md-3 col-sm-4" label="COMPÕE BASE" name="VEI_COMPOEBASEICMS" value={vendaItemModal.VEI_COMPOEBASEICMS} set={setVendaItemModal} options={selectSimNao} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldDrop size="col-lg-2 col-md-3 col-sm-4" label="COMPÕE BASE ST" name="VEI_COMPOEBASEICMSST" value={vendaItemModal.VEI_COMPOEBASEICMSST} set={setVendaItemModal} options={selectSimNao} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="BASE CÁLCULO" name="VEI_BASEICMS" value={vendaItemModal.VEI_BASEICMS} readOnly disabled/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="BASE CÁLCULO ST" name="VEI_BASEICMSST" value={vendaItemModal.VEI_BASEICMSST} readOnly disabled/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. ICMS" name="VEI_ALIQICMS" value={vendaItemModal.VEI_ALIQICMS} set={setVendaItemModal} minDigits={2} maxDigits={2} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. INTERESTADUAL" name="VEI_ALIQICMSINTER" value={vendaItemModal.VEI_ALIQICMSINTER} set={setVendaItemModal} minDigits={2} maxDigits={2} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. INT. PARTILHA" name="VEI_ALIQICMSINTERPART" value={vendaItemModal.VEI_ALIQICMSINTERPART} set={setVendaItemModal} minDigits={2} maxDigits={2} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. ICMS ST" name="VEI_ALIQICMSST" value={vendaItemModal.VEI_ALIQICMSST} set={setVendaItemModal} minDigits={2} maxDigits={2} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. ICMS ST" name="VEI_ALIQICMSST" value={vendaItemModal.VEI_ALIQICMSST} set={setVendaItemModal} minDigits={2} maxDigits={2} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="MARGEM ADIC. ST" name="VEI_ALIQICMSADICST" value={vendaItemModal.VEI_ALIQICMSADICST} set={setVendaItemModal} minDigits={2} maxDigits={2} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. FCP" name="VEI_ALIQFCP" value={vendaItemModal.VEI_ALIQFCP} set={setVendaItemModal} minDigits={2} maxDigits={2} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. FCP ST" name="VEI_ALIQFCPST" value={vendaItemModal.VEI_ALIQFCPST} set={setVendaItemModal} minDigits={2} maxDigits={2} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR ICMS" name="VEI_VALORICMS" value={vendaItemModal.VEI_VALORICMS} readOnly disabled/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR ICMS ST" name="VEI_VALORICMSST" value={vendaItemModal.VEI_VALORICMSST} readOnly disabled/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="ICMS REMETENTE" name="VEI_VALORICMSUFREMET" value={vendaItemModal.VEI_VALORICMSUFREMET} readOnly disabled/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="ICMS DESTINATÁRIO" name="VEI_VALORICMSUFDEST" value={vendaItemModal.VEI_VALORICMSUFDEST} readOnly disabled/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR FCP" name="VEI_VALORFCP" value={vendaItemModal.VEI_VALORFCP} readOnly disabled/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR FCP ST" name="VEI_VALORFCPST" value={vendaItemModal.VEI_VALORFCPST} readOnly disabled/>
                        </div>
                    </PettTabPanel>
                    <PettTabPanel header="IPI">
                        <div className="row g-1">
                            <PettFieldLoc size="col-lg-2 col-md-2 col-sm-12" label="CST IPI" name="VEI_CSTIPI" value={vendaItemModal.VEI_CSTIPI} set={setVendaItemModal} onClick={() => setShowIpiLoc(true)} onBlur={(e) => localizar(IPI, e.target.value, setVendaItemModal, mapaIpi)} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldText size="col-lg-4 col-md-4 col-sm-12" label="DESCRIÇÃO CST IPI" name="IPI_DESCRICAO" value={vendaItemModal.IPI_DESCRICAO} readOnly disabled/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="BASE CALC." name="VEI_BASEIPI" value={vendaItemModal.VEI_BASEIPI} readOnly disabled/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR IPI" name="VEI_VALORIPI" value={vendaItemModal.VEI_VALORIPI} readOnly disabled/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. IPI" name="VEI_ALIQIPI" value={vendaItemModal.VEI_ALIQIPI} set={setVendaItemModal} minDigits={2} maxDigits={2} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldText size="col-lg-2 col-md-3 col-sm-4" label="ENQUADRAMENTO" name="VEI_ENQUADRAMENTOIPI" value={vendaItemModal.VEI_ENQUADRAMENTOIPI} set={setVendaItemModal} readOnly={disableFields} disabled={disableFields} keyfilter="int"/>
                        </div>
                    </PettTabPanel>
                    <PettTabPanel header="PIS">
                        <div className="row g-1">
                            <PettFieldLoc size="col-lg-2 col-md-2 col-sm-12" label="CST PIS" name="VEI_CSTPIS" value={vendaItemModal.VEI_CSTPIS} set={setVendaItemModal} onClick={() => setShowPisLoc(true)} onBlur={(e) => localizar(PISCOFINS, e.target.value, setVendaItemModal, mapaPis)} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldText size="col-lg-4 col-md-4 col-sm-12" label="DESCRIÇÃO CST PIS" name="PIS_DESCRICAO" value={vendaItemModal.PIS_DESCRICAO} readOnly disabled/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="BASE CALC." name="VEI_BASEPIS" value={vendaItemModal.VEI_BASEPIS} readOnly disabled/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR PIS" name="VEI_VALORPIS" value={vendaItemModal.VEI_VALORPIS} readOnly disabled/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. PIS" name="VEI_ALIQPIS" value={vendaItemModal.VEI_ALIQPIS} set={setVendaItemModal} minDigits={2} maxDigits={2} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="BASE CALC. ST" name="VEI_BASEPISST" value={vendaItemModal.VEI_BASEPISST} readOnly disabled/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR PIS ST" name="VEI_VALORPISST" value={vendaItemModal.VEI_VALORPISST} readOnly disabled/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. PIS ST" name="VEI_ALIQPISST" value={vendaItemModal.VEI_ALIQPISST} set={setVendaItemModal} minDigits={2} maxDigits={2} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldDrop size="col-lg-2 col-md-3 col-sm-4" label="COMPÕE TOTAL" name="VEI_SOMAPISST" value={vendaItemModal.VEI_SOMAPISST} set={setVendaItemModal} options={selectSimNao} readOnly={disableFields} disabled={disableFields}/>
                        </div>
                    </PettTabPanel>
                    <PettTabPanel header="COFINS">
                        <div className="row g-1">
                            <PettFieldLoc size="col-lg-2 col-md-2 col-sm-12" label="CST COFINS" name="VEI_CSTCOFINS" value={vendaItemModal.VEI_CSTCOFINS} set={setVendaItemModal} onClick={() => setShowCofinsLoc(true)} onBlur={(e) => localizar(PISCOFINS, e.target.value, setVendaItemModal, mapaCofins)} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldText size="col-lg-4 col-md-4 col-sm-12" label="DESCRIÇÃO CST COFINS" name="PIS_DESCRICAO1" value={vendaItemModal.PIS_DESCRICAO1} readOnly disabled/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="BASE CALC." name="VEI_BASECOFINS" value={vendaItemModal.VEI_BASECOFINS} readOnly disabled/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR COFINS" name="VEI_VALORCOFINS" value={vendaItemModal.VEI_VALORCOFINS} readOnly disabled/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. COFINS" name="VEI_ALIQCOFINS" value={vendaItemModal.VEI_ALIQCOFINS} set={setVendaItemModal} minDigits={2} maxDigits={2} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="BASE CALC. ST" name="VEI_BASECOFINSST" value={vendaItemModal.VEI_BASECOFINSST} readOnly disabled/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR COFINS ST" name="VEI_VALORCOFINSST" value={vendaItemModal.VEI_VALORCOFINSST} readOnly disabled/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. COFINS ST" name="VEI_ALIQCOFINSST" value={vendaItemModal.VEI_ALIQCOFINSST} set={setVendaItemModal} minDigits={2} maxDigits={2} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldDrop size="col-lg-2 col-md-3 col-sm-4" label="COMPÕE TOTAL" name="VEI_SOMACOFINSST" value={vendaItemModal.VEI_SOMACOFINSST} set={setVendaItemModal} options={selectSimNao} readOnly={disableFields} disabled={disableFields}/>
                        </div>
                    </PettTabPanel>
                    <PettTabPanel header="ISS">
                        <div className="row g-1">
                            <PettFieldLoc size="col-lg-2 col-md-2 col-sm-12" label="TIPO SERVIÇO" name="VEI_TIPOISS" value={vendaItemModal.VEI_TIPOISS} set={setVendaItemModal} onClick={() => setShowIssLoc(true)} onBlur={(e) => localizar(ISS, e.target.value, setVendaItemModal, mapaIss)} mask="999999" readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldText size="col-lg-4 col-md-4 col-sm-12" label="DESCRIÇÃO TIPO SERVIÇO" name="ISS_DESCRICAO" value={vendaItemModal.ISS_DESCRICAO} readOnly disabled/>
                            <PettFieldDrop size="col-lg-6 col-md-6 col-sm-12" label="INDICADOR ISS" name="VEI_INDICADORISS" value={vendaItemModal.VEI_INDICADORISS} set={setVendaItemModal} options={selectIndicadorIss} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldDrop size="col-lg-6 col-md-6 col-sm-12" label="INCENTIVO FISCAL" name="VEI_INCENTIVOFISCAL" value={vendaItemModal.VEI_INCENTIVOFISCAL} set={setVendaItemModal} options={selectSimNao} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. ISS" name="VEI_ALIQISS" value={vendaItemModal.VEI_ALIQISS} set={setVendaItemModal} minDigits={2} maxDigits={2} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="BASE CALC." name="VEI_BASEISS" value={vendaItemModal.VEI_BASEISS} readOnly disabled/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR ISS" name="VEI_VALORISS" value={vendaItemModal.VEI_VALORISS} readOnly disabled/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR DEDUÇÃO" name="VEI_VALORISSDEDUCAO" value={vendaItemModal.VEI_VALORISSDEDUCAO} set={setVendaItemModal} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR RETENÇÃO" name="VEI_VALORISSRETENCAO" value={vendaItemModal.VEI_VALORISSRETENCAO} set={setVendaItemModal} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR OUTROS" name="VEI_VALORISSOUTROS" value={vendaItemModal.VEI_VALORISSOUTROS} set={setVendaItemModal} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR DESC. COND." name="VEI_VALORISSDESCCOND" value={vendaItemModal.VEI_VALORISSDESCCOND} set={setVendaItemModal} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR DESC. INCOND." name="VEI_VALORISSDESCINCOND" value={vendaItemModal.VEI_VALORISSDESCINCOND} set={setVendaItemModal} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldLoc size="col-lg-2 col-md-3 col-sm-4" label="CIDADE FG" name="VEI_CIDADEISS" value={vendaItemModal.VEI_CIDADEISS} set={setVendaItemModal} onClick={() => setShowCidadesLoc(true)} readOnly disabled={disableFields}/>
                            <PettFieldLoc size="col-lg-2 col-md-3 col-sm-4" label="PAIS FG" name="VEI_PAISISS" value={vendaItemModal.VEI_PAISISS} set={setVendaItemModal} onClick={() => setShowPaisesLoc(true)} readOnly disabled={disableFields}/>
                        </div>
                    </PettTabPanel>
                    <PettTabPanel header="IBS/CBS">
                        <PettIf condicional={!disableFields}>
                            <div className="mb-2">
                                <PettButton caption="Aplicar outra regra fiscal" icone="search" click={() => setShowRegrasFiscaisLoc(true)}/>
                            </div>
                        </PettIf>
                        <div className="row g-1">
                            <PettFieldText size="col-lg-2 col-md-3 col-sm-4" label="CLASS. TRIBUTÁRIA" name="VEI_CLASSTRIBIBSCBS" value={vendaItemModal.VEI_CLASSTRIBIBSCBS} set={setVendaItemModal} keyfilter="int" readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldText size="col-lg-2 col-md-3 col-sm-4" label="CRÉD. PRES. IBS" name="VEI_IBSCREDITOPRES" value={vendaItemModal.VEI_IBSCREDITOPRES} set={setVendaItemModal} keyfilter="int" readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldText size="col-lg-2 col-md-3 col-sm-4" label="CRÉD. PRES. CBS" name="VEI_CBSCREDITOPRES" value={vendaItemModal.VEI_CBSCREDITOPRES} set={setVendaItemModal} keyfilter="int" readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldText size="col-lg-4 col-md-6 col-sm-8" label="DFE REF" name="VEI_DFEREF" value={vendaItemModal.VEI_DFEREF} set={setVendaItemModal} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldText size="col-lg-2 col-md-3 col-sm-4" label="DFE REF ITEM" name="VEI_DFEREFITEM" value={vendaItemModal.VEI_DFEREFITEM} set={setVendaItemModal} keyfilter="int" readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="BASE IBS/CBS" name="VEI_BASEIBSCBS" value={vendaItemModal.VEI_BASEIBSCBS} readOnly disabled/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR TOTAL IBS" name="VEI_VALORIBS" value={vendaItemModal.VEI_VALORIBS} readOnly disabled/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR CBS" name="VEI_VALORCBS" value={vendaItemModal.VEI_VALORCBS} readOnly disabled/>
                        </div>
                        <div className="row g-1 mt-2">
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. IBS MUN." name="VEI_ALIQIBSMUN" value={vendaItemModal.VEI_ALIQIBSMUN} set={setVendaItemModal} minDigits={2} maxDigits={4} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. IBS MUN. DIF." name="VEI_ALIQIBSMUNDIF" value={vendaItemModal.VEI_ALIQIBSMUNDIF} set={setVendaItemModal} minDigits={2} maxDigits={4} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. IBS MUN. RED." name="VEI_ALIQIBSMUNRED" value={vendaItemModal.VEI_ALIQIBSMUNRED} set={setVendaItemModal} minDigits={2} maxDigits={4} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. IBS MUN. EFET." name="VEI_ALIQIBSMUNEFE" value={vendaItemModal.VEI_ALIQIBSMUNEFE} minDigits={2} maxDigits={4} readOnly disabled/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR IBS MUN. DEV." name="VEI_VALORIBSMUNDEV" value={vendaItemModal.VEI_VALORIBSMUNDEV} set={setVendaItemModal} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR IBS MUN. DIF." name="VEI_VALORIBSMUNDIF" value={vendaItemModal.VEI_VALORIBSMUNDIF} readOnly disabled/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR IBS MUN." name="VEI_VALORIBSMUN" value={vendaItemModal.VEI_VALORIBSMUN} readOnly disabled/>
                        </div>
                        <div className="row g-1 mt-2">
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. IBS UF" name="VEI_ALIQIBSUF" value={vendaItemModal.VEI_ALIQIBSUF} set={setVendaItemModal} minDigits={2} maxDigits={4} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. IBS UF DIF." name="VEI_ALIQIBSUFDIF" value={vendaItemModal.VEI_ALIQIBSUFDIF} set={setVendaItemModal} minDigits={2} maxDigits={4} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. IBS UF RED." name="VEI_ALIQIBSUFRED" value={vendaItemModal.VEI_ALIQIBSUFRED} set={setVendaItemModal} minDigits={2} maxDigits={4} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. IBS UF EFET." name="VEI_ALIQIBSUFEFE" value={vendaItemModal.VEI_ALIQIBSUFEFE} minDigits={2} maxDigits={4} readOnly disabled/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR IBS UF DEV." name="VEI_VALORIBSUFDEV" value={vendaItemModal.VEI_VALORIBSUFDEV} set={setVendaItemModal} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR IBS UF DIF." name="VEI_VALORIBSUFDIF" value={vendaItemModal.VEI_VALORIBSUFDIF} readOnly disabled/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR IBS UF" name="VEI_VALORIBSUF" value={vendaItemModal.VEI_VALORIBSUF} readOnly disabled/>
                        </div>
                        <div className="row g-1 mt-2">
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. CBS" name="VEI_ALIQCBS" value={vendaItemModal.VEI_ALIQCBS} set={setVendaItemModal} minDigits={2} maxDigits={4} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. CBS DIF." name="VEI_ALIQCBSDIF" value={vendaItemModal.VEI_ALIQCBSDIF} set={setVendaItemModal} minDigits={2} maxDigits={4} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. CBS RED." name="VEI_ALIQCBSRED" value={vendaItemModal.VEI_ALIQCBSRED} set={setVendaItemModal} minDigits={2} maxDigits={4} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. CBS EFET." name="VEI_ALIQCBSEFE" value={vendaItemModal.VEI_ALIQCBSEFE} minDigits={2} maxDigits={4} readOnly disabled/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR CBS DEV." name="VEI_VALORCBSDEV" value={vendaItemModal.VEI_VALORCBSDEV} set={setVendaItemModal} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR CBS DIF." name="VEI_VALORCBSDIF" value={vendaItemModal.VEI_VALORCBSDIF} readOnly disabled/>
                        </div>
                        <div className="row g-1 mt-2">
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. IBS CRÉD. PRES." name="VEI_ALIQIBSCREDPRES" value={vendaItemModal.VEI_ALIQIBSCREDPRES} set={setVendaItemModal} minDigits={2} maxDigits={4} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR IBS CRÉD. PRES." name="VEI_VALORIBSCREDPRES" value={vendaItemModal.VEI_VALORIBSCREDPRES} set={setVendaItemModal} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="IBS CRÉD. PRES. SUSP." name="VEI_VALORIBSCREDPRESSUS" value={vendaItemModal.VEI_VALORIBSCREDPRESSUS} set={setVendaItemModal} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. CBS CRÉD. PRES." name="VEI_ALIQCBSCREDPRES" value={vendaItemModal.VEI_ALIQCBSCREDPRES} set={setVendaItemModal} minDigits={2} maxDigits={4} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR CBS CRÉD. PRES." name="VEI_VALORCBSCREDPRES" value={vendaItemModal.VEI_VALORCBSCREDPRES} set={setVendaItemModal} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="CBS CRÉD. PRES. SUSP." name="VEI_VALORCBSCREDPRESSUS" value={vendaItemModal.VEI_VALORCBSCREDPRESSUS} set={setVendaItemModal} readOnly={disableFields} disabled={disableFields}/>
                        </div>
                    </PettTabPanel>
                    <PettTabPanel header="IS">
                        <div className="row g-1">
                            <PettFieldText size="col-lg-2 col-md-3 col-sm-4" label="CLASS. TRIBUTÁRIA IS" name="VEI_CLASSTRIBIS" value={vendaItemModal.VEI_CLASSTRIBIS} set={setVendaItemModal} keyfilter="int" readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="BASE IS" name="VEI_BASEIS" value={vendaItemModal.VEI_BASEIS} readOnly disabled/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. IS" name="VEI_ALIQIS" value={vendaItemModal.VEI_ALIQIS} set={setVendaItemModal} minDigits={2} maxDigits={4} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. IS ESPECÍFICA" name="VEI_ALIQISESP" value={vendaItemModal.VEI_ALIQISESP} set={setVendaItemModal} minDigits={2} maxDigits={4} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR IS" name="VEI_VALORIS" value={vendaItemModal.VEI_VALORIS} readOnly disabled/>
                        </div>
                    </PettTabPanel>
                    <PettTabPanel header="Importação">
                        <div className="row g-1">
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="BASE CALC." name="VEI_BASEII" value={vendaItemModal.VEI_BASEII} set={setVendaItemModal} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. II" name="VEI_ALIQII" value={vendaItemModal.VEI_ALIQII} set={setVendaItemModal} minDigits={2} maxDigits={2} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR II" name="VEI_VALORII" value={vendaItemModal.VEI_VALORII} set={setVendaItemModal} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR ADUANA" name="VEI_VALORADUANA" value={vendaItemModal.VEI_VALORADUANA} set={setVendaItemModal} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR IOF" name="VEI_VALORIOF" value={vendaItemModal.VEI_VALORIOF} set={setVendaItemModal} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldText size="col-lg-2 col-md-3 col-sm-4" label="NUM. REGISTRO DI" name="VEI_DINUMERO" value={vendaItemModal.VEI_DINUMERO} set={setVendaItemModal} readOnly={disableFields} disabled={disableFields} keyfilter="int"/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR AFRMM" name="VEI_VALORAFRMM" value={vendaItemModal.VEI_VALORAFRMM} set={setVendaItemModal} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldDate size="col-lg-2 col-md-3 col-sm-4" label="DATA DI" name="VEI_DIDATA" value={vendaItemModal.VEI_DIDATA} set={setVendaItemModal} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldText size="col-lg-2 col-md-3 col-sm-4" label="LOCAL DESEMBARAÇO" name="VEI_DIDESEMBARACOLOCAL" value={vendaItemModal.VEI_DIDESEMBARACOLOCAL} set={setVendaItemModal} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldDate size="col-lg-2 col-md-3 col-sm-4" label="DATA DESEMBARAÇO" name="VEI_DIDESEMBARACODATA" value={vendaItemModal.VEI_DIDESEMBARACODATA} set={setVendaItemModal} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldText size="col-lg-2 col-md-3 col-sm-4" label="UF DESEMBARAÇO" name="VEI_DIDESEMBARACOUF" value={vendaItemModal.VEI_DIDESEMBARACOUF} set={setVendaItemModal} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldDrop size="col-lg-6 col-md-6 col-sm-12" label="VIA DE TRANSPORTE" name="VEI_DITRANSPORTE" value={vendaItemModal.VEI_DITRANSPORTE} set={setVendaItemModal} options={selectViaTransporte} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldDrop size="col-lg-6 col-md-6 col-sm-12" label="INTERMEDIO DI" name="VEI_DIINTERMEDIO" value={vendaItemModal.VEI_DIINTERMEDIO} set={setVendaItemModal} options={selectIntermedio} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldMask size="col-lg-2 col-md-3 col-sm-4" label="CNPJ ADQUIRENTE" name="VEI_DICNPJ" value={vendaItemModal.VEI_DICNPJ} set={setVendaItemModal} mask="99.999.999/9999-99" readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldText size="col-lg-2 col-md-3 col-sm-4" label="UF ADQUIRENTE" name="VEI_DITERCEIROUF" value={vendaItemModal.VEI_DITERCEIROUF} set={setVendaItemModal} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldText size="col-lg-2 col-md-3 col-sm-4" label="CÓD EXPORTADOR" name="VEI_DIEXPORTADORCOD" value={vendaItemModal.VEI_DIEXPORTADORCOD} set={setVendaItemModal} readOnly={disableFields} disabled={disableFields}/>
                        </div>
                    </PettTabPanel>
                    <PettTabPanel header="Exportação">
                        <div className="row g-1">
                            <PettFieldText size="col-lg-2 col-md-3 col-sm-4" length="15" label="EX DRAWBACK" name="VEI_EXDRAWBACK" value={vendaItemModal.VEI_EXDRAWBACK} set={setVendaItemModal} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldText size="col-lg-2 col-md-3 col-sm-4" length="15" label="REGISTRO EXPORTAÇÃO" name="VEI_EXREGISTRO" value={vendaItemModal.VEI_EXREGISTRO} set={setVendaItemModal} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldText size="col-lg-2 col-md-3 col-sm-4" length="15" label="QUANTIDADE EXPORTADA" name="VEI_EXQUANTIDADE" value={vendaItemModal.VEI_EXQUANTIDADE} set={setVendaItemModal} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldText size="col-lg-2 col-md-3 col-sm-4" length="80" label="CHAVE DE ACESSO" name="VEI_EXCHAVEACESSO" value={vendaItemModal.VEI_EXCHAVEACESSO} set={setVendaItemModal} readOnly={disableFields} disabled={disableFields}/>
                        </div>
                    </PettTabPanel>
                    <PettTabPanel header="Informações Adicionais">
                        <div className="row g-1">
                            <PettFieldTextArea size="col-lg-12 col-md-12 col-sm-12" label="INFORMAÇÕES ADICIONAIS" name="VEI_INFOADICIONAL" value={vendaItemModal.VEI_INFOADICIONAL} set={setVendaItemModal} readOnly={disableFields} disabled={disableFields}/>
                        </div>
                    </PettTabPanel>
                    <PettTabPanel header="ICMS Retido">
                        <div className="row g-1">
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="BASE CALC." name="VEI_BASEICMSSTRET" value={vendaItemModal.VEI_BASEICMSSTRET} set={setVendaItemModal} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldFloat size="col-lg-2 col-md-3 col-sm-4" label="ALIQ. ST RETIDO" name="VEI_ALIQICMSSTRET" value={vendaItemModal.VEI_ALIQICMSSTRET} set={setVendaItemModal} minDigits={2} maxDigits={2} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR ST RETIDO" name="VEI_VALORICMSSTRET" value={vendaItemModal.VEI_VALORICMSSTRET} set={setVendaItemModal} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR ICMS SUBSTITUTO" name="VEI_VALORICMSSUBSTITUTO" value={vendaItemModal.VEI_VALORICMSSUBSTITUTO} set={setVendaItemModal} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldMoney size="col-lg-2 col-md-3 col-sm-4" label="VALOR ICMS DESONERADO" name="VEI_VALORICMSDESONERADO" value={vendaItemModal.VEI_VALORICMSDESONERADO} set={setVendaItemModal} readOnly={disableFields} disabled={disableFields}/>
                            <PettFieldDrop size="col-lg-6 col-md-6 col-sm-12" label="MOTIVO DESONERACAO" name="VEI_DESONERACAO" value={vendaItemModal.VEI_DESONERACAO} set={setVendaItemModal} options={selectDesoneracao} readOnly={disableFields} disabled={disableFields}/>
                        </div>
                    </PettTabPanel>
                </PettTab>

                <PettModal.Footer>
                    <div className="w-100 d-flex justify-content-end">
                        <PettIf condicional={venda.VED_STATUS==="A"}>
                            <PettButton caption="Salvar" icone="checkmark" click={() => salvar()}  className="me-1"/>
                            <PettButton caption="Cancelar" icone="cancel" click={hCancelar}  className="me-1"/>
                            <PettIf condicional={vendaItemModal.VEI_CODIGO!==""}>
                                <PettButton caption="Excluir Item" icone="minus" click={hExcluir}  className="ms-auto"/>
                            </PettIf>
                        </PettIf>
                        <PettIf condicional={venda.VED_STATUS!=="A"}>
                            <PettButton caption="Fechar" icone="cancel" click={hCancelar} />
                        </PettIf>
                    </div>
                </PettModal.Footer>

            </PettModal>
            <AlmoxarifadosLoc showModal={showAlmoxarifadosLoc} onCloseModal={(data) => { selecionar(data, setVendaItemModal, mapaAlmoxarifados); setShowAlmoxarifadosLoc(false); }}/>
            <BeneficiosLoc showModal={showBeneficiosLoc} onCloseModal={(data) => { selecionar(data, setVendaItemModal, mapaBeneficios); setShowBeneficiosLoc(false); }}/>
            <CidadesLoc showModal={showCidadesLoc} onCloseModal={(data) => { selecionar(data, setVendaItemModal, mapaCidades); setShowCidadesLoc(false); }}/>
            <ClassFiscalLoc showModal={showClassFiscalLoc} onCloseModal={(data) => { selecionar(data, setVendaItemModal, mapaClassFiscal); setShowClassFiscalLoc(false); }}/>
            <IcmsLoc showModal={showIcmsLoc} onCloseModal={(data) => { selecionar(data, setVendaItemModal, mapaIcms); setShowIcmsLoc(false); }}/>
            <IpiLoc showModal={showIpiLoc} onCloseModal={(data) => { selecionar(data, setVendaItemModal, mapaIpi); setShowIpiLoc(false); }}/>
            <IssLoc showModal={showIssLoc} onCloseModal={(data) => { selecionar(data, setVendaItemModal, mapaIss); setShowIssLoc(false); }}/>
            <NaturezasLoc showModal={showNaturezasLoc} onCloseModal={(data) => { selecionar(data, setVendaItemModal, mapaNaturezas); setShowNaturezasLoc(false); }}/>
            <PaisesLoc showModal={showPaisesLoc} onCloseModal={(data) => { selecionar(data, setVendaItemModal, mapaPaises); setShowPaisesLoc(false); }}/>
            <PisCofinsLoc showModal={showPisLoc} onCloseModal={(data) => { selecionar(data, setVendaItemModal, mapaPis); setShowPisLoc(false); }}/>
            <PisCofinsLoc showModal={showCofinsLoc} onCloseModal={(data) => { selecionar(data, setVendaItemModal, mapaCofins); setShowCofinsLoc(false); }}/>
            <ProdutosLoc showModal={showProdutosLoc} onCloseModal={produtosLocClose}/>
            <PettIf condicional={showRegrasFiscaisLoc}>
                <RegrasFiscaisLoc showModal={showRegrasFiscaisLoc} onCloseModal={regrasFiscaisLocClose}/>
            </PettIf>
        </PettIf>
    </>
}

export default VendasItens;
