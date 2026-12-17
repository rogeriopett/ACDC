//Atualizacoes:
//2026.12.15 - Criada: parametros da empresa (parte do FormParametros do Firenet), rota firenet/parametros. As abas do Firenet
//             viram itens do PettDrawer; os codigos usam os localizadores, e a descricao (DESC_<campo>) vem do Phill.
//             Campos da aba Certificado do Firenet distribuidos nos itens NF-e, CT-e e MDF-e; responsavel pela retencao da NFS-e
//             com as opcoes da NFS-e (selectRetencaoRespIss); vender composto: SIM, NAO e PERGUNTAR.
//2026.12.15 - Campos escritos direto com os PettField* (sem funcoes auxiliares) e listas de opcoes no Combox (select*).
import { useContext, useEffect, useState } from 'react';

import { PettButton } from 'pett-componentes';
import { PettDrawer } from 'pett-componentes';
import { PettDrawerItem } from 'pett-componentes';
import { PettFieldDate } from 'pett-componentes';
import { PettFieldDrop } from 'pett-componentes';
import { PettFieldFloat } from 'pett-componentes';
import { PettFieldLoc } from 'pett-componentes';
import { PettFieldMask } from 'pett-componentes';
import { PettFieldPass } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettFieldTextArea } from 'pett-componentes';
import { PettIf } from 'pett-componentes';
import { PettMensagem } from 'pett-componentes';

import Api from '../../Api';
import { AuthContext } from '../../Contextos/Auth';
import { useLocalizar, ALMOXARIFADOS, ASSUNTOS, ATIVIDADES, CLASSFISCAL, CLIENTES, CONDICOES, CONTAS, DESPESAS, ETIQUETAS, FAMILIAS, FORNECEDORES, GRUPOS, ICMS, IPI, LOCAIS, MAILINGS, MARCAS, NATUREZAS, PISCOFINS, PRODUTOS, RECEITAS, REGRASFISCAIS, TAXAS, UNIDADES, VENDEDORES } from '../../Hooks/useLocalizar';
import BarraOpcoes from '../../Componentes/BarraOpcoes';
import BarraSuperior from '../../Componentes/BarraSuperior';
import ColunaCentral from '../../Componentes/ColunaCentral';
import Loading from '../../Componentes/Loading';
import Rodape from '../../Componentes/Rodape';
import AlmoxarifadosLoc from '../../Componentes/Localizadores/AlmoxarifadosLoc';
import AssuntosLoc from '../../Componentes/Localizadores/AssuntosLoc';
import AtividadesLoc from '../../Componentes/Localizadores/AtividadesLoc';
import ClassFiscalLoc from '../../Componentes/Localizadores/ClassFiscalLoc';
import ClientesLoc from '../../Componentes/Localizadores/ClientesLoc';
import CondicoesLoc from '../../Componentes/Localizadores/CondicoesLoc';
import ContasLoc from '../../Componentes/Localizadores/ContasLoc';
import DespesasLoc from '../../Componentes/Localizadores/DespesasLoc';
import EtiquetasLoc from '../../Componentes/Localizadores/EtiquetasLoc';
import FamiliasLoc from '../../Componentes/Localizadores/FamiliasLoc';
import FornecedoresLoc from '../../Componentes/Localizadores/FornecedoresLoc';
import GruposLoc from '../../Componentes/Localizadores/GruposLoc';
import IcmsLoc from '../../Componentes/Localizadores/IcmsLoc';
import IpiLoc from '../../Componentes/Localizadores/IpiLoc';
import LocaisLoc from '../../Componentes/Localizadores/LocaisLoc';
import MailingsLoc from '../../Componentes/Localizadores/MailingsLoc';
import MarcasLoc from '../../Componentes/Localizadores/MarcasLoc';
import NaturezasLoc from '../../Componentes/Localizadores/NaturezasLoc';
import PisCofinsLoc from '../../Componentes/Localizadores/PisCofinsLoc';
import ProdutosLoc from '../../Componentes/Localizadores/ProdutosLoc';
import ReceitasLoc from '../../Componentes/Localizadores/ReceitasLoc';
import RegrasFiscaisLoc from '../../Componentes/Localizadores/RegrasFiscaisLoc';
import TaxasLoc from '../../Componentes/Localizadores/TaxasLoc';
import UnidadesLoc from '../../Componentes/Localizadores/UnidadesLoc';
import VendedoresLoc from '../../Componentes/Localizadores/VendedoresLoc';
import { selectAmbientes, selectBoletoPadrao, selectCodigoExpresso, selectComissaoPor, selectEntradaSaida, selectFrete, selectFusos, selectGnreReceita, selectHoras,
         selectIntermediador, selectLibCrypt, selectLibHttp, selectLibSsl, selectLibXmlSign, selectProvedorNfse, selectRetencaoIss, selectRetencaoRespIss,
         selectServicosPrint, selectSimNao, selectTabelaPreco, selectTipoAtendimento, selectTipoConsumidor, selectTipoDanfce, selectTipoEmissaoNfe,
         selectValorPorcentagem, selectVenderComposto, selectVersaoCte, selectVersaoMdfe, selectVersaoNfe, selectVersaoNfse } from '../../Combox';
import { tratarCatch } from '../../Funcoes';

const ENDPOINT = 'firenet/parametros';

// localizadores: tabela do useLocalizar, modal e colunas de codigo e descricao do registro escolhido.
const LOCS = {
    ALMOXARIFADOS: { tabela: ALMOXARIFADOS, Loc: AlmoxarifadosLoc, codigo: 'ALM_CODIGO', descricao: 'ALM_DESCRICAO' },
    ASSUNTOS:      { tabela: ASSUNTOS,      Loc: AssuntosLoc,      codigo: 'ASS_CODIGO', descricao: 'ASS_DESCRICAO' },
    ATIVIDADES:    { tabela: ATIVIDADES,    Loc: AtividadesLoc,    codigo: 'ATI_CODIGO', descricao: 'ATI_DESCRICAO' },
    CLASSFISCAL:   { tabela: CLASSFISCAL,   Loc: ClassFiscalLoc,   codigo: 'CLF_CODIGO', descricao: 'CLF_DESCRICAO' },
    CLIENTES:      { tabela: CLIENTES,      Loc: ClientesLoc,      codigo: 'CLI_CODIGO', descricao: 'CLI_NOME' },
    CONDICOES:     { tabela: CONDICOES,     Loc: CondicoesLoc,     codigo: 'CPG_CODIGO', descricao: 'CPG_DESCRICAO' },
    CONTAS:        { tabela: CONTAS,        Loc: ContasLoc,        codigo: 'CON_CODIGO', descricao: 'CON_NOME' },
    DESPESAS:      { tabela: DESPESAS,      Loc: DespesasLoc,      codigo: 'DES_CODIGO', descricao: 'DES_DESCRICAO' },
    ETIQUETAS:     { tabela: ETIQUETAS,     Loc: EtiquetasLoc,     codigo: 'ETQ_CODIGO', descricao: 'ETQ_DESCRICAO' },
    FAMILIAS:      { tabela: FAMILIAS,      Loc: FamiliasLoc,      codigo: 'FAM_CODIGO', descricao: 'FAM_DESCRICAO' },
    FORNECEDORES:  { tabela: FORNECEDORES,  Loc: FornecedoresLoc,  codigo: 'FOR_CODIGO', descricao: 'FOR_NOME' },
    GRUPOS:        { tabela: GRUPOS,        Loc: GruposLoc,        codigo: 'GRU_CODIGO', descricao: 'GRU_DESCRICAO' },
    ICMS:          { tabela: ICMS,          Loc: IcmsLoc,          codigo: 'ICM_CODIGO', descricao: 'ICM_DESCRICAO' },
    IPI:           { tabela: IPI,           Loc: IpiLoc,           codigo: 'IPI_CODIGO', descricao: 'IPI_DESCRICAO' },
    LOCAIS:        { tabela: LOCAIS,        Loc: LocaisLoc,        codigo: 'LCA_CODIGO', descricao: 'LCA_DESCRICAO' },
    MAILINGS:      { tabela: MAILINGS,      Loc: MailingsLoc,      codigo: 'MAI_CODIGO', descricao: 'MAI_DESCRICAO' },
    MARCAS:        { tabela: MARCAS,        Loc: MarcasLoc,        codigo: 'MAR_CODIGO', descricao: 'MAR_DESCRICAO' },
    NATUREZAS:     { tabela: NATUREZAS,     Loc: NaturezasLoc,     codigo: 'NAT_CODIGO', descricao: 'NAT_DESCRICAO' },
    PISCOFINS:     { tabela: PISCOFINS,     Loc: PisCofinsLoc,     codigo: 'PIS_CODIGO', descricao: 'PIS_DESCRICAO' },
    PRODUTOS:      { tabela: PRODUTOS,      Loc: ProdutosLoc,      codigo: 'PRO_CODIGO', descricao: 'PRO_NOME' },
    RECEITAS:      { tabela: RECEITAS,      Loc: ReceitasLoc,      codigo: 'REC_CODIGO', descricao: 'REC_DESCRICAO' },
    REGRASFISCAIS: { tabela: REGRASFISCAIS, Loc: RegrasFiscaisLoc, codigo: 'RGF_CODIGO', descricao: 'RGF_DESCRICAO' },
    TAXAS:         { tabela: TAXAS,         Loc: TaxasLoc,         codigo: 'TAX_CODIGO', descricao: 'TAX_DESCRICAO' },
    UNIDADES:      { tabela: UNIDADES,      Loc: UnidadesLoc,      codigo: 'UNI_CODIGO', descricao: 'UNI_DESCRICAO' },
    VENDEDORES:    { tabela: VENDEDORES,    Loc: VendedoresLoc,    codigo: 'VEN_CODIGO', descricao: 'VEN_NOME' },
};

// campos NOT NULL da PARAMETROS (o Phill tambem confere).
const OBRIGATORIOS = {
    PAR_CLI_VENDEDOR: 'Vendedor padrão (Clientes / Fornecedores)',
    PAR_CLI_TELEVENDA: 'Televendas padrão (Clientes / Fornecedores)',
    PAR_CLI_ATIVIDADE: 'Ramo de atividade padrão (Clientes / Fornecedores)',
    PAR_CLI_MAILING: 'Mailing padrão (Clientes / Fornecedores)',
    PAR_CONDICAOPADRAO: 'Condição de pagamento padrão (Clientes / Fornecedores)',
    PAR_DESPESAPADRAO: 'Tipo de despesa padrão (Financeiro)',
    PAR_RECEITAPADRAO: 'Tipo de receita padrão (Financeiro)',
    PAR_CONTAPADRAO: 'Conta corrente padrão (Financeiro)',
    PAR_ALMOXARIFADOPADRAO: 'Almoxarifado padrão (Vendas)',
    PAR_EXPEDIDOR: 'Expedidor (Vendas)',
};

function ParametrosFirenet() {
    const { logout, empresaSelecionada } = useContext(AuthContext);
    const { localizar, selecionar } = useLocalizar();
    const [ par, setPar ] = useState({});
    const [ carregando, setCarregando ] = useState(true);
    const [ salvando, setSalvando ] = useState(false);
    const [ loc, setLoc ] = useState(null); // { campo, tipo } do localizador aberto

    async function chamar(op, dados = {}) {
        const formData = new FormData();
        formData.set('op', op);
        formData.set('empresa', empresaSelecionada.value);
        for (const campo in dados) formData.set(campo, dados[campo]);
        const response = await Api.post(ENDPOINT, formData);
        if (response.data.erro==='S') throw response;
        return response.data.msg;
    }

    async function carregar() {
        setCarregando(true);
        try {
            setPar(await chamar('visualizar'));
        } catch (error) {
            setPar({});
            tratarCatch('ParametrosFirenet visualizar', error, logout);
        }
        setCarregando(false);
    }

    useEffect(() => {
        carregar();
        //eslint-disable-next-line
    },[]);

    async function salvar() {
        const faltando = Object.keys(OBRIGATORIOS).filter(campo => String(par[campo] ?? '').trim()==='');
        if (faltando.length) {
            PettMensagem.aviso('Ooops!', 'Informe: ' + faltando.map(campo => OBRIGATORIOS[campo]).join('; ') + '.');
            return;
        }
        // vao so os campos PAR_ (as descricoes DESC_ e o APIBRASILSENHA ficam).
        const dados = {};
        for (const campo in par) {
            if (campo.startsWith('PAR_') && campo!=='PAR_CODIGO') dados[campo] = par[campo]===null || par[campo]===undefined ? '' : String(par[campo]);
        }
        setSalvando(true);
        try {
            setPar(await chamar('atualizar', dados));
            PettMensagem.sucesso('Yessss!', 'Parâmetros atualizados com sucesso!');
        } catch (error) {
            tratarCatch('ParametrosFirenet atualizar', error, logout);
        }
        setSalvando(false);
    }

    // codigo e descricao (DESC_<campo>) do registro escolhido no localizador.
    const mapa = (campo, tipo) => ({ [campo]: LOCS[tipo].codigo, ['DESC_' + campo]: LOCS[tipo].descricao });

    const abrirLoc = (campo, tipo) => setLoc({ campo, tipo });

    const sairLoc = (campo, tipo, e) => localizar(LOCS[tipo].tabela, e.target.value, setPar, mapa(campo, tipo));

    const LocAberto = loc ? LOCS[loc.tipo].Loc : null;

    return <>
        <BarraSuperior/>
        <BarraOpcoes titulo="Parâmetros" linkBack="/">
            <PettButton caption="Salvar" icone={salvando ? 'loading_white' : 'checkmark'} animado={salvando} disabled={salvando || carregando || !par.PAR_CODIGO} click={() => salvar()}/>
            <PettButton caption="Recarregar" icone="reset" disabled={salvando || carregando} click={() => carregar()}/>
        </BarraOpcoes>

        <ColunaCentral left="false" right="false" className="container-fluid pt-3">
            <PettIf condicional={carregando}>
                <Loading/>
            </PettIf>

            <PettIf condicional={!carregando && !par.PAR_CODIGO}>
                <p className="lead mb-5">Não foi possível carregar os parâmetros.</p>
            </PettIf>

            <PettIf condicional={!carregando && !!par.PAR_CODIGO}>
                <PettDrawer className="mt-3 mb-5">
                    <PettDrawerItem header="Geral" defaultOpen>
                        <div className="row g-1 mb-1">
                            <PettFieldDrop size="col-lg-3 col-md-4 col-sm-6" label="INÍCIO HORÁRIO COMERCIAL" name="PAR_HRCOMERCIALINICIO" value={par.PAR_HRCOMERCIALINICIO ?? ''} set={setPar} options={selectHoras}/>
                            <PettFieldDrop size="col-lg-3 col-md-4 col-sm-6" label="FIM HORÁRIO COMERCIAL" name="PAR_HRCOMERCIALFIM" value={par.PAR_HRCOMERCIALFIM ?? ''} set={setPar} options={selectHoras}/>
                            <PettFieldDrop size="col-lg-3 col-md-4 col-sm-6" label="FUSO HORÁRIO" name="PAR_FUSOHORARIO" value={par.PAR_FUSOHORARIO ?? ''} set={setPar} options={selectFusos}/>
                        </div>
                        <div className="row g-1 mb-1">
                            <PettFieldText size="col-lg-6 col-md-8 col-12" label="CHAVE DA API CNPJÁ" name="PAR_CHAVECNPJA" value={par.PAR_CHAVECNPJA ?? ''} set={setPar} upper={false}/>
                        </div>
                    </PettDrawerItem>

                    <PettDrawerItem header="Clientes / Fornecedores">
                        <div className="row g-1 mb-1">
                            <PettFieldLoc size="col-lg-1 col-md-2 col-3" label="VENDEDOR" name="PAR_CLI_VENDEDOR" value={par.PAR_CLI_VENDEDOR} set={setPar} onClick={() => abrirLoc('PAR_CLI_VENDEDOR', 'VENDEDORES')} onBlur={(e) => sairLoc('PAR_CLI_VENDEDOR', 'VENDEDORES', e)}/>
                            <PettFieldText size="col-lg-5 col-md-4 col-9" label="NOME VENDEDOR" name="DESC_PAR_CLI_VENDEDOR" value={par.DESC_PAR_CLI_VENDEDOR ?? ''} readOnly disabled/>
                            <PettFieldLoc size="col-lg-1 col-md-2 col-3" label="TELEVENDAS" name="PAR_CLI_TELEVENDA" value={par.PAR_CLI_TELEVENDA} set={setPar} onClick={() => abrirLoc('PAR_CLI_TELEVENDA', 'VENDEDORES')} onBlur={(e) => sairLoc('PAR_CLI_TELEVENDA', 'VENDEDORES', e)}/>
                            <PettFieldText size="col-lg-5 col-md-4 col-9" label="NOME TELEVENDAS" name="DESC_PAR_CLI_TELEVENDA" value={par.DESC_PAR_CLI_TELEVENDA ?? ''} readOnly disabled/>
                        </div>
                        <div className="row g-1 mb-1">
                            <PettFieldLoc size="col-lg-1 col-md-2 col-3" label="ATIVIDADE" name="PAR_CLI_ATIVIDADE" value={par.PAR_CLI_ATIVIDADE} set={setPar} onClick={() => abrirLoc('PAR_CLI_ATIVIDADE', 'ATIVIDADES')} onBlur={(e) => sairLoc('PAR_CLI_ATIVIDADE', 'ATIVIDADES', e)}/>
                            <PettFieldText size="col-lg-5 col-md-4 col-9" label="DESCRIÇÃO ATIVIDADE" name="DESC_PAR_CLI_ATIVIDADE" value={par.DESC_PAR_CLI_ATIVIDADE ?? ''} readOnly disabled/>
                            <PettFieldLoc size="col-lg-1 col-md-2 col-3" label="MAILING" name="PAR_CLI_MAILING" value={par.PAR_CLI_MAILING} set={setPar} onClick={() => abrirLoc('PAR_CLI_MAILING', 'MAILINGS')} onBlur={(e) => sairLoc('PAR_CLI_MAILING', 'MAILINGS', e)}/>
                            <PettFieldText size="col-lg-5 col-md-4 col-9" label="DESCRIÇÃO MAILING" name="DESC_PAR_CLI_MAILING" value={par.DESC_PAR_CLI_MAILING ?? ''} readOnly disabled/>
                        </div>
                        <div className="row g-1 mb-1">
                            <PettFieldLoc size="col-lg-1 col-md-2 col-3" label="LOCAL TRAB." name="PAR_LOCALPADRAO" value={par.PAR_LOCALPADRAO} set={setPar} onClick={() => abrirLoc('PAR_LOCALPADRAO', 'LOCAIS')} onBlur={(e) => sairLoc('PAR_LOCALPADRAO', 'LOCAIS', e)}/>
                            <PettFieldText size="col-lg-5 col-md-4 col-9" label="DESCRIÇÃO LOCAL DE TRABALHO" name="DESC_PAR_LOCALPADRAO" value={par.DESC_PAR_LOCALPADRAO ?? ''} readOnly disabled/>
                            <PettFieldLoc size="col-lg-1 col-md-2 col-3" label="LOCAL ESTUDO" name="PAR_LOCALESTUDAPADRAO" value={par.PAR_LOCALESTUDAPADRAO} set={setPar} onClick={() => abrirLoc('PAR_LOCALESTUDAPADRAO', 'LOCAIS')} onBlur={(e) => sairLoc('PAR_LOCALESTUDAPADRAO', 'LOCAIS', e)}/>
                            <PettFieldText size="col-lg-5 col-md-4 col-9" label="DESCRIÇÃO LOCAL DE ESTUDO" name="DESC_PAR_LOCALESTUDAPADRAO" value={par.DESC_PAR_LOCALESTUDAPADRAO ?? ''} readOnly disabled/>
                        </div>
                        <div className="row g-1 mb-1">
                            <PettFieldLoc size="col-lg-1 col-md-2 col-3" label="CONDIÇÃO" name="PAR_CONDICAOPADRAO" value={par.PAR_CONDICAOPADRAO} set={setPar} onClick={() => abrirLoc('PAR_CONDICAOPADRAO', 'CONDICOES')} onBlur={(e) => sairLoc('PAR_CONDICAOPADRAO', 'CONDICOES', e)}/>
                            <PettFieldText size="col-lg-5 col-md-4 col-9" label="DESCRIÇÃO CONDIÇÃO" name="DESC_PAR_CONDICAOPADRAO" value={par.DESC_PAR_CONDICAOPADRAO ?? ''} readOnly disabled/>
                            <PettFieldLoc size="col-lg-1 col-md-2 col-3" label="TRANSPORT." name="PAR_TRANSPORTADORAPADRAO" value={par.PAR_TRANSPORTADORAPADRAO} set={setPar} onClick={() => abrirLoc('PAR_TRANSPORTADORAPADRAO', 'FORNECEDORES')} onBlur={(e) => sairLoc('PAR_TRANSPORTADORAPADRAO', 'FORNECEDORES', e)}/>
                            <PettFieldText size="col-lg-5 col-md-4 col-9" label="NOME TRANSPORTADORA" name="DESC_PAR_TRANSPORTADORAPADRAO" value={par.DESC_PAR_TRANSPORTADORAPADRAO ?? ''} readOnly disabled/>
                        </div>
                        <div className="row g-1 mb-1">
                            <PettFieldLoc size="col-lg-1 col-md-2 col-3" label="TAXA" name="PAR_TAXAPADRAO" value={par.PAR_TAXAPADRAO} set={setPar} onClick={() => abrirLoc('PAR_TAXAPADRAO', 'TAXAS')} onBlur={(e) => sairLoc('PAR_TAXAPADRAO', 'TAXAS', e)}/>
                            <PettFieldText size="col-lg-5 col-md-4 col-9" label="DESCRIÇÃO TAXA" name="DESC_PAR_TAXAPADRAO" value={par.DESC_PAR_TAXAPADRAO ?? ''} readOnly disabled/>
                        </div>
                        <div className="row g-1 mb-1">
                            <PettFieldDrop size="col-lg-3 col-md-4 col-sm-6" label="BLOQUEAR VENDA COMO PADRÃO?" name="PAR_CLI_BLOQUEARVENDA" value={par.PAR_CLI_BLOQUEARVENDA ?? ''} set={setPar} options={selectSimNao}/>
                            <PettFieldFloat size="col-lg-3 col-md-4 col-sm-6" label="LIMITE DE CRÉDITO PADRÃO" name="PAR_LIMITECREDITO" value={par.PAR_LIMITECREDITO ?? ''} set={setPar}/>
                            <PettFieldDrop size="col-lg-3 col-md-4 col-sm-6" label="VER TODOS OS CLIENTES NO MOBILE?" name="PAR_CLIENTESTODOS" value={par.PAR_CLIENTESTODOS ?? ''} set={setPar} options={selectSimNao}/>
                            <PettFieldDrop size="col-lg-3 col-md-4 col-sm-6" label="TIPO DE FRETE PADRÃO" name="PAR_FRETEPORCONTA" value={par.PAR_FRETEPORCONTA ?? ''} set={setPar} options={selectFrete}/>
                        </div>
                        <div className="row g-1 mb-1">
                            <PettFieldLoc size="col-lg-1 col-md-2 col-3" label="ASSUNTO" name="PAR_CLIENTESANEXOSEMAIL" value={par.PAR_CLIENTESANEXOSEMAIL} set={setPar} onClick={() => abrirLoc('PAR_CLIENTESANEXOSEMAIL', 'ASSUNTOS')} onBlur={(e) => sairLoc('PAR_CLIENTESANEXOSEMAIL', 'ASSUNTOS', e)}/>
                            <PettFieldText size="col-lg-5 col-md-4 col-9" label="ASSUNTO DOS ANEXOS DO CLIENTE" name="DESC_PAR_CLIENTESANEXOSEMAIL" value={par.DESC_PAR_CLIENTESANEXOSEMAIL ?? ''} readOnly disabled/>
                            <PettFieldLoc size="col-lg-1 col-md-2 col-3" label="ASSUNTO" name="PAR_FORNECEDORESANEXOSEMAIL" value={par.PAR_FORNECEDORESANEXOSEMAIL} set={setPar} onClick={() => abrirLoc('PAR_FORNECEDORESANEXOSEMAIL', 'ASSUNTOS')} onBlur={(e) => sairLoc('PAR_FORNECEDORESANEXOSEMAIL', 'ASSUNTOS', e)}/>
                            <PettFieldText size="col-lg-5 col-md-4 col-9" label="ASSUNTO DOS ANEXOS DO FORNECEDOR" name="DESC_PAR_FORNECEDORESANEXOSEMAIL" value={par.DESC_PAR_FORNECEDORESANEXOSEMAIL ?? ''} readOnly disabled/>
                        </div>
                        <h6 className="mt-3">Pontuação</h6>
                        <div className="row g-1 mb-1">
                            <PettFieldDrop size="col-lg-3 col-md-4 col-sm-6" label="CALCULAR PONTUAÇÃO?" name="PAR_CALCULARPONTUACAO" value={par.PAR_CALCULARPONTUACAO ?? ''} set={setPar} options={selectSimNao}/>
                            <PettFieldFloat size="col-lg-3 col-md-4 col-sm-6" label="COTAÇÃO PONTOS R$/1" name="PAR_COTACAOPONTOS" value={par.PAR_COTACAOPONTOS ?? ''} set={setPar}/>
                        </div>
                    </PettDrawerItem>

                    <PettDrawerItem header="Comandas">
                        <div className="row g-1 mb-1">
                            <PettFieldLoc size="col-lg-1 col-md-2 col-3" label="CLIENTE" name="PAR_COMANDASCLIENTE" value={par.PAR_COMANDASCLIENTE} set={setPar} onClick={() => abrirLoc('PAR_COMANDASCLIENTE', 'CLIENTES')} onBlur={(e) => sairLoc('PAR_COMANDASCLIENTE', 'CLIENTES', e)}/>
                            <PettFieldText size="col-lg-5 col-md-4 col-9" label="NOME CLIENTE PADRÃO" name="DESC_PAR_COMANDASCLIENTE" value={par.DESC_PAR_COMANDASCLIENTE ?? ''} readOnly disabled/>
                        </div>
                    </PettDrawerItem>

                    <PettDrawerItem header="Compras">
                        <div className="row g-1 mb-1">
                            <PettFieldLoc size="col-lg-1 col-md-2 col-3" label="ASSUNTO" name="PAR_COMPRAEMAILASSUNTO" value={par.PAR_COMPRAEMAILASSUNTO} set={setPar} onClick={() => abrirLoc('PAR_COMPRAEMAILASSUNTO', 'ASSUNTOS')} onBlur={(e) => sairLoc('PAR_COMPRAEMAILASSUNTO', 'ASSUNTOS', e)}/>
                            <PettFieldText size="col-lg-5 col-md-4 col-9" label="ASSUNTO DO E-MAIL DO PEDIDO" name="DESC_PAR_COMPRAEMAILASSUNTO" value={par.DESC_PAR_COMPRAEMAILASSUNTO ?? ''} readOnly disabled/>
                        </div>
                        <div className="row g-1 mb-1">
                            <PettFieldText size="col-lg-6 col-md-8 col-12" label="ENVIAR CÓPIA DOS E-MAILS PARA" name="PAR_COMPRASEMAILBCC" value={par.PAR_COMPRASEMAILBCC ?? ''} set={setPar} upper={false}/>
                            <PettFieldDrop size="col-lg-3 col-md-4 col-12" label="VERIFICAR CHAVE DE ACESSO?" name="PAR_CHECARSPED" value={par.PAR_CHECARSPED ?? ''} set={setPar} options={selectSimNao}/>
                        </div>
                    </PettDrawerItem>

                    <PettDrawerItem header="CT-e">
                        <div className="row g-1 mb-1">
                            <PettFieldDrop size="col-lg-2 col-md-3 col-6" label="VERSÃO XML CTE" name="PAR_VERSAOXMLCTE" value={par.PAR_VERSAOXMLCTE ?? ''} set={setPar} options={selectVersaoCte}/>
                            <PettFieldDrop size="col-lg-2 col-md-3 col-6" label="TIPO AMBIENTE" name="PAR_TIPOAMBIENTECTE" value={par.PAR_TIPOAMBIENTECTE ?? ''} set={setPar} options={selectAmbientes}/>
                            <PettFieldText size="col-lg-2 col-md-3 col-6" label="SIGLA WS" name="PAR_SIGLAWSCTE" value={par.PAR_SIGLAWSCTE ?? ''} set={setPar} length={4}/>
                            <PettFieldText size="col-lg-2 col-md-3 col-6" label="SIGLA UF" name="PAR_SIGLAUFCTE" value={par.PAR_SIGLAUFCTE ?? ''} set={setPar} length={2}/>
                            <PettFieldText size="col-lg-4 col-md-12 col-12" label="LICENÇA DLL" name="PAR_LICENCADLLCTE" value={par.PAR_LICENCADLLCTE ?? ''} set={setPar} upper={false}/>
                        </div>
                        <div className="row g-1 mb-1">
                            <PettFieldText size="col-lg-2 col-md-3 col-6" label="MODELO CTE" name="PAR_CTEMODELO" value={par.PAR_CTEMODELO ?? ''} set={setPar} keyfilter="int"/>
                            <PettFieldText size="col-lg-2 col-md-3 col-6" label="SÉRIE CTE" name="PAR_CTESERIE" value={par.PAR_CTESERIE ?? ''} set={setPar} keyfilter="int"/>
                            <PettFieldText size="col-lg-2 col-md-3 col-6" label="RNTRC DO EMITENTE" name="PAR_RNTRC" value={par.PAR_RNTRC ?? ''} set={setPar}/>
                            <PettFieldDrop size="col-lg-2 col-md-3 col-6" label="PRÉ-VISUALIZAR O DACTE?" name="PAR_CTEVISUALIZARDACTE" value={par.PAR_CTEVISUALIZARDACTE ?? ''} set={setPar} options={selectSimNao}/>
                            <PettFieldFloat size="col-lg-4 col-md-12 col-12" label="ALÍQ. APROXIMADA DE TRIBUTOS" name="PAR_CTEALIQTRIBUTOS" value={par.PAR_CTEALIQTRIBUTOS ?? ''} set={setPar}/>
                        </div>
                        <div className="row g-1 mb-1">
                            <PettFieldText size="col-lg-1 col-md-2 col-3" label="VEÍCULO" name="PAR_CTE_VEICULO" value={par.PAR_CTE_VEICULO ?? ''} set={setPar} keyfilter="int"/>
                            <PettFieldText size="col-lg-5 col-md-4 col-9" label="DESCRIÇÃO VEÍCULO PADRÃO" name="DESC_PAR_CTE_VEICULO" value={par.DESC_PAR_CTE_VEICULO ?? ''} readOnly disabled/>
                            <PettFieldLoc size="col-lg-1 col-md-2 col-3" label="CST ICMS" name="PAR_CTE_CSTICMS" value={par.PAR_CTE_CSTICMS} set={setPar} onClick={() => abrirLoc('PAR_CTE_CSTICMS', 'ICMS')} onBlur={(e) => sairLoc('PAR_CTE_CSTICMS', 'ICMS', e)}/>
                            <PettFieldText size="col-lg-5 col-md-4 col-9" label="DESCRIÇÃO CST ICMS" name="DESC_PAR_CTE_CSTICMS" value={par.DESC_PAR_CTE_CSTICMS ?? ''} readOnly disabled/>
                        </div>
                        <div className="row g-1 mb-1">
                            <PettFieldLoc size="col-lg-1 col-md-2 col-3" label="ASSUNTO" name="PAR_CTEEMAILASSUNTO" value={par.PAR_CTEEMAILASSUNTO} set={setPar} onClick={() => abrirLoc('PAR_CTEEMAILASSUNTO', 'ASSUNTOS')} onBlur={(e) => sairLoc('PAR_CTEEMAILASSUNTO', 'ASSUNTOS', e)}/>
                            <PettFieldText size="col-lg-5 col-md-4 col-9" label="ASSUNTO DO E-MAIL DO CTE" name="DESC_PAR_CTEEMAILASSUNTO" value={par.DESC_PAR_CTEEMAILASSUNTO ?? ''} readOnly disabled/>
                            <PettFieldLoc size="col-lg-1 col-md-2 col-3" label="ASSUNTO" name="PAR_CTECCEEMAILASSUNTO" value={par.PAR_CTECCEEMAILASSUNTO} set={setPar} onClick={() => abrirLoc('PAR_CTECCEEMAILASSUNTO', 'ASSUNTOS')} onBlur={(e) => sairLoc('PAR_CTECCEEMAILASSUNTO', 'ASSUNTOS', e)}/>
                            <PettFieldText size="col-lg-5 col-md-4 col-9" label="ASSUNTO DO E-MAIL DA CCE" name="DESC_PAR_CTECCEEMAILASSUNTO" value={par.DESC_PAR_CTECCEEMAILASSUNTO ?? ''} readOnly disabled/>
                        </div>
                    </PettDrawerItem>

                    <PettDrawerItem header="MDF-e">
                        <div className="row g-1 mb-1">
                            <PettFieldDrop size="col-lg-2 col-md-3 col-6" label="VERSÃO XML MDFE" name="PAR_VERSAOXMLMDFE" value={par.PAR_VERSAOXMLMDFE ?? ''} set={setPar} options={selectVersaoMdfe}/>
                            <PettFieldDrop size="col-lg-2 col-md-3 col-6" label="TIPO AMBIENTE" name="PAR_TIPOAMBIENTEMDFE" value={par.PAR_TIPOAMBIENTEMDFE ?? ''} set={setPar} options={selectAmbientes}/>
                            <PettFieldText size="col-lg-2 col-md-3 col-6" label="SIGLA WS" name="PAR_SIGLAWSMDFE" value={par.PAR_SIGLAWSMDFE ?? ''} set={setPar} length={4}/>
                            <PettFieldText size="col-lg-2 col-md-3 col-6" label="SIGLA UF" name="PAR_SIGLAUFMDFE" value={par.PAR_SIGLAUFMDFE ?? ''} set={setPar} length={2}/>
                            <PettFieldText size="col-lg-4 col-md-12 col-12" label="LICENÇA DLL" name="PAR_LICENCADLLMDFE" value={par.PAR_LICENCADLLMDFE ?? ''} set={setPar} upper={false}/>
                        </div>
                        <div className="row g-1 mb-1">
                            <PettFieldText size="col-lg-2 col-md-3 col-6" label="MODELO MDFE" name="PAR_MDFEMODELO" value={par.PAR_MDFEMODELO ?? ''} set={setPar} keyfilter="int"/>
                            <PettFieldText size="col-lg-2 col-md-3 col-6" label="SÉRIE MDFE" name="PAR_MDFESERIE" value={par.PAR_MDFESERIE ?? ''} set={setPar} keyfilter="int"/>
                        </div>
                    </PettDrawerItem>

                    <PettDrawerItem header="Corretora">
                        <div className="row g-1 mb-1">
                            <PettFieldLoc size="col-lg-1 col-md-2 col-3" label="ASSUNTO" name="PAR_SEGUROSANEXOSEMAIL" value={par.PAR_SEGUROSANEXOSEMAIL} set={setPar} onClick={() => abrirLoc('PAR_SEGUROSANEXOSEMAIL', 'ASSUNTOS')} onBlur={(e) => sairLoc('PAR_SEGUROSANEXOSEMAIL', 'ASSUNTOS', e)}/>
                            <PettFieldText size="col-lg-5 col-md-4 col-9" label="ASSUNTO DOS ANEXOS DO SEGURO" name="DESC_PAR_SEGUROSANEXOSEMAIL" value={par.DESC_PAR_SEGUROSANEXOSEMAIL ?? ''} readOnly disabled/>
                        </div>
                    </PettDrawerItem>

                    <PettDrawerItem header="Escolar">
                        <div className="row g-1 mb-1">
                            <PettFieldText size="col-lg-2 col-md-4 col-12" label="HORA AULA" name="PAR_HORAAULA" value={par.PAR_HORAAULA ?? ''} set={setPar}/>
                            <PettFieldDrop size="col-lg-3 col-md-4 col-sm-6" label="GERAR CALENDÁRIO EM FERIADOS?" name="PAR_AULASFERIADOS" value={par.PAR_AULASFERIADOS ?? ''} set={setPar} options={selectSimNao}/>
                            <PettFieldDrop size="col-lg-3 col-md-4 col-sm-6" label="MATRÍCULA SEM VENDA DE MATERIAL?" name="PAR_MATRICULASEMMATERIAL" value={par.PAR_MATRICULASEMMATERIAL ?? ''} set={setPar} options={selectSimNao}/>
                        </div>
                        <div className="row g-1 mb-1">
                            <PettFieldLoc size="col-lg-1 col-md-2 col-3" label="FAMÍLIA" name="PAR_FAMILIACURSOS" value={par.PAR_FAMILIACURSOS} set={setPar} onClick={() => abrirLoc('PAR_FAMILIACURSOS', 'FAMILIAS')} onBlur={(e) => sairLoc('PAR_FAMILIACURSOS', 'FAMILIAS', e)}/>
                            <PettFieldText size="col-lg-5 col-md-4 col-9" label="FAMÍLIA DOS CURSOS" name="DESC_PAR_FAMILIACURSOS" value={par.DESC_PAR_FAMILIACURSOS ?? ''} readOnly disabled/>
                            <PettFieldLoc size="col-lg-1 col-md-2 col-3" label="FAMÍLIA" name="PAR_FAMILIAMATERIAIS" value={par.PAR_FAMILIAMATERIAIS} set={setPar} onClick={() => abrirLoc('PAR_FAMILIAMATERIAIS', 'FAMILIAS')} onBlur={(e) => sairLoc('PAR_FAMILIAMATERIAIS', 'FAMILIAS', e)}/>
                            <PettFieldText size="col-lg-5 col-md-4 col-9" label="FAMÍLIA DOS MATERIAIS" name="DESC_PAR_FAMILIAMATERIAIS" value={par.DESC_PAR_FAMILIAMATERIAIS ?? ''} readOnly disabled/>
                        </div>
                        <h6 className="mt-3">Conceitos (nota inicial e final)</h6>
                        <div className="row g-1 mb-1">
                            <PettFieldFloat size="col-lg-1 col-md-2 col-3" label="A+ DE" name="PAR_CONCEITOAPLUSINICIAL" value={par.PAR_CONCEITOAPLUSINICIAL ?? ''} set={setPar}/>
                            <PettFieldFloat size="col-lg-1 col-md-2 col-3" label="A+ ATÉ" name="PAR_CONCEITOAPLUSFINAL" value={par.PAR_CONCEITOAPLUSFINAL ?? ''} set={setPar}/>
                            <PettFieldFloat size="col-lg-1 col-md-2 col-3" label="A DE" name="PAR_CONCEITOAINICIAL" value={par.PAR_CONCEITOAINICIAL ?? ''} set={setPar}/>
                            <PettFieldFloat size="col-lg-1 col-md-2 col-3" label="A ATÉ" name="PAR_CONCEITOAFINAL" value={par.PAR_CONCEITOAFINAL ?? ''} set={setPar}/>
                            <PettFieldFloat size="col-lg-1 col-md-2 col-3" label="A- DE" name="PAR_CONCEITOAMINUSINICIAL" value={par.PAR_CONCEITOAMINUSINICIAL ?? ''} set={setPar}/>
                            <PettFieldFloat size="col-lg-1 col-md-2 col-3" label="A- ATÉ" name="PAR_CONCEITOAMINUSFINAL" value={par.PAR_CONCEITOAMINUSFINAL ?? ''} set={setPar}/>
                        </div>
                        <div className="row g-1 mb-1">
                            <PettFieldFloat size="col-lg-1 col-md-2 col-3" label="B+ DE" name="PAR_CONCEITOBPLUSINICIAL" value={par.PAR_CONCEITOBPLUSINICIAL ?? ''} set={setPar}/>
                            <PettFieldFloat size="col-lg-1 col-md-2 col-3" label="B+ ATÉ" name="PAR_CONCEITOBPLUSFINAL" value={par.PAR_CONCEITOBPLUSFINAL ?? ''} set={setPar}/>
                            <PettFieldFloat size="col-lg-1 col-md-2 col-3" label="B DE" name="PAR_CONCEITOBINICIAL" value={par.PAR_CONCEITOBINICIAL ?? ''} set={setPar}/>
                            <PettFieldFloat size="col-lg-1 col-md-2 col-3" label="B ATÉ" name="PAR_CONCEITOBFINAL" value={par.PAR_CONCEITOBFINAL ?? ''} set={setPar}/>
                            <PettFieldFloat size="col-lg-1 col-md-2 col-3" label="B- DE" name="PAR_CONCEITOBMINUSINICIAL" value={par.PAR_CONCEITOBMINUSINICIAL ?? ''} set={setPar}/>
                            <PettFieldFloat size="col-lg-1 col-md-2 col-3" label="B- ATÉ" name="PAR_CONCEITOBMINUSFINAL" value={par.PAR_CONCEITOBMINUSFINAL ?? ''} set={setPar}/>
                        </div>
                        <div className="row g-1 mb-1">
                            <PettFieldFloat size="col-lg-1 col-md-2 col-3" label="C+ DE" name="PAR_CONCEITOCPLUSINICIAL" value={par.PAR_CONCEITOCPLUSINICIAL ?? ''} set={setPar}/>
                            <PettFieldFloat size="col-lg-1 col-md-2 col-3" label="C+ ATÉ" name="PAR_CONCEITOCPLUSFINAL" value={par.PAR_CONCEITOCPLUSFINAL ?? ''} set={setPar}/>
                            <PettFieldFloat size="col-lg-1 col-md-2 col-3" label="C DE" name="PAR_CONCEITOCINICIAL" value={par.PAR_CONCEITOCINICIAL ?? ''} set={setPar}/>
                            <PettFieldFloat size="col-lg-1 col-md-2 col-3" label="C ATÉ" name="PAR_CONCEITOCFINAL" value={par.PAR_CONCEITOCFINAL ?? ''} set={setPar}/>
                            <PettFieldFloat size="col-lg-1 col-md-2 col-3" label="C- DE" name="PAR_CONCEITOCMINUSINICIAL" value={par.PAR_CONCEITOCMINUSINICIAL ?? ''} set={setPar}/>
                            <PettFieldFloat size="col-lg-1 col-md-2 col-3" label="C- ATÉ" name="PAR_CONCEITOCMINUSFINAL" value={par.PAR_CONCEITOCMINUSFINAL ?? ''} set={setPar}/>
                        </div>
                        <div className="row g-1 mb-1">
                            <PettFieldFloat size="col-lg-1 col-md-2 col-3" label="D+ DE" name="PAR_CONCEITODPLUSINICIAL" value={par.PAR_CONCEITODPLUSINICIAL ?? ''} set={setPar}/>
                            <PettFieldFloat size="col-lg-1 col-md-2 col-3" label="D+ ATÉ" name="PAR_CONCEITODPLUSFINAL" value={par.PAR_CONCEITODPLUSFINAL ?? ''} set={setPar}/>
                            <PettFieldFloat size="col-lg-1 col-md-2 col-3" label="D DE" name="PAR_CONCEITODINICIAL" value={par.PAR_CONCEITODINICIAL ?? ''} set={setPar}/>
                            <PettFieldFloat size="col-lg-1 col-md-2 col-3" label="D ATÉ" name="PAR_CONCEITODFINAL" value={par.PAR_CONCEITODFINAL ?? ''} set={setPar}/>
                            <PettFieldFloat size="col-lg-1 col-md-2 col-3" label="D- DE" name="PAR_CONCEITODMINUSINICIAL" value={par.PAR_CONCEITODMINUSINICIAL ?? ''} set={setPar}/>
                            <PettFieldFloat size="col-lg-1 col-md-2 col-3" label="D- ATÉ" name="PAR_CONCEITODMINUSFINAL" value={par.PAR_CONCEITODMINUSFINAL ?? ''} set={setPar}/>
                        </div>
                        <div className="row g-1 mb-1">
                            <PettFieldFloat size="col-lg-1 col-md-2 col-3" label="E DE" name="PAR_CONCEITOEINICIAL" value={par.PAR_CONCEITOEINICIAL ?? ''} set={setPar}/>
                            <PettFieldFloat size="col-lg-1 col-md-2 col-3" label="E ATÉ" name="PAR_CONCEITOEFINAL" value={par.PAR_CONCEITOEFINAL ?? ''} set={setPar}/>
                        </div>
                    </PettDrawerItem>

                    <PettDrawerItem header="Financeiro">
                        <div className="row g-1 mb-1">
                            <PettFieldLoc size="col-lg-1 col-md-2 col-3" label="DESPESA" name="PAR_DESPESAPADRAO" value={par.PAR_DESPESAPADRAO} set={setPar} onClick={() => abrirLoc('PAR_DESPESAPADRAO', 'DESPESAS')} onBlur={(e) => sairLoc('PAR_DESPESAPADRAO', 'DESPESAS', e)}/>
                            <PettFieldText size="col-lg-5 col-md-4 col-9" label="TIPO DE DESPESA PADRÃO" name="DESC_PAR_DESPESAPADRAO" value={par.DESC_PAR_DESPESAPADRAO ?? ''} readOnly disabled/>
                            <PettFieldLoc size="col-lg-1 col-md-2 col-3" label="RECEITA" name="PAR_RECEITAPADRAO" value={par.PAR_RECEITAPADRAO} set={setPar} onClick={() => abrirLoc('PAR_RECEITAPADRAO', 'RECEITAS')} onBlur={(e) => sairLoc('PAR_RECEITAPADRAO', 'RECEITAS', e)}/>
                            <PettFieldText size="col-lg-5 col-md-4 col-9" label="TIPO DE RECEITA PADRÃO" name="DESC_PAR_RECEITAPADRAO" value={par.DESC_PAR_RECEITAPADRAO ?? ''} readOnly disabled/>
                        </div>
                        <div className="row g-1 mb-1">
                            <PettFieldLoc size="col-lg-1 col-md-2 col-3" label="CONTA" name="PAR_CONTAPADRAO" value={par.PAR_CONTAPADRAO} set={setPar} onClick={() => abrirLoc('PAR_CONTAPADRAO', 'CONTAS')} onBlur={(e) => sairLoc('PAR_CONTAPADRAO', 'CONTAS', e)}/>
                            <PettFieldText size="col-lg-5 col-md-4 col-9" label="CONTA CORRENTE PADRÃO" name="DESC_PAR_CONTAPADRAO" value={par.DESC_PAR_CONTAPADRAO ?? ''} readOnly disabled/>
                            <PettFieldLoc size="col-lg-1 col-md-2 col-3" label="CONTA" name="PAR_CONTALOCALPADRAO" value={par.PAR_CONTALOCALPADRAO} set={setPar} onClick={() => abrirLoc('PAR_CONTALOCALPADRAO', 'CONTAS')} onBlur={(e) => sairLoc('PAR_CONTALOCALPADRAO', 'CONTAS', e)}/>
                            <PettFieldText size="col-lg-5 col-md-4 col-9" label="CAIXA INTERNO" name="DESC_PAR_CONTALOCALPADRAO" value={par.DESC_PAR_CONTALOCALPADRAO ?? ''} readOnly disabled/>
                        </div>
                        <div className="row g-1 mb-1">
                            <PettFieldText size="col-lg-3 col-md-4 col-sm-6" label={'"JUROS APÓS" PARA QUANTOS DIAS'} name="PAR_REE_DTJUROSAPOS" value={par.PAR_REE_DTJUROSAPOS ?? ''} set={setPar} keyfilter="int"/>
                            <PettFieldFloat size="col-lg-3 col-md-4 col-sm-6" label="% JUROS MENSAL (CONTAS A RECEBER)" name="PAR_JUROSMENSAL" value={par.PAR_JUROSMENSAL ?? ''} set={setPar}/>
                            <PettFieldDrop size="col-lg-2 col-md-4 col-sm-6" label="MULTA EM" name="PAR_MULTATIPO" value={par.PAR_MULTATIPO ?? ''} set={setPar} options={selectValorPorcentagem}/>
                            <PettFieldFloat size="col-lg-2 col-md-4 col-sm-6" label="% MULTA" name="PAR_MULTAPORC" value={par.PAR_MULTAPORC ?? ''} set={setPar}/>
                            <PettFieldFloat size="col-lg-2 col-md-4 col-sm-6" label="VALOR DA MULTA" name="PAR_VALORMULTA" value={par.PAR_VALORMULTA ?? ''} set={setPar}/>
                        </div>
                        <div className="row g-1 mb-1">
                            <PettFieldDrop size="col-lg-3 col-md-4 col-sm-6" label="COBRAR DESCONTO APÓS O VENCIMENTO?" name="PAR_COBRARDESCONTO" value={par.PAR_COBRARDESCONTO ?? ''} set={setPar} options={selectSimNao}/>
                            <PettFieldDrop size="col-lg-3 col-md-4 col-sm-6" label="ACRÉSCIMO APÓS O VENCIMENTO POR" name="PAR_ACRESCIMOPOR" value={par.PAR_ACRESCIMOPOR ?? ''} set={setPar} options={selectValorPorcentagem}/>
                            <PettFieldFloat size="col-lg-3 col-md-4 col-sm-6" label="% ACRÉSCIMO" name="PAR_ACRESCIMOPORC" value={par.PAR_ACRESCIMOPORC ?? ''} set={setPar}/>
                            <PettFieldFloat size="col-lg-3 col-md-4 col-sm-6" label="VALOR ACRÉSCIMO" name="PAR_ACRESCIMOVALOR" value={par.PAR_ACRESCIMOVALOR ?? ''} set={setPar}/>
                        </div>
                        <div className="row g-1 mb-1">
                            <PettFieldFloat size="col-lg-3 col-md-4 col-sm-6" label="VALOR DO BOLETO" name="PAR_VALORBOLETO" value={par.PAR_VALORBOLETO ?? ''} set={setPar}/>
                            <PettFieldDrop size="col-lg-3 col-md-4 col-sm-6" label="IMPRIMIR BOLETO IMPRIME" name="PAR_BOLETOPADRAO" value={par.PAR_BOLETOPADRAO ?? ''} set={setPar} options={selectBoletoPadrao}/>
                            <PettFieldDrop size="col-lg-3 col-md-4 col-sm-6" label="IMPRIMIR O CÓDIGO DA PROMISSÓRIA?" name="PAR_PROMISSORIASCODIGO" value={par.PAR_PROMISSORIASCODIGO ?? ''} set={setPar} options={selectSimNao}/>
                        </div>
                        <div className="row g-1 mb-1">
                            <PettFieldLoc size="col-lg-1 col-md-2 col-3" label="ASSUNTO" name="PAR_BOLETOSEMAILASSUNTO" value={par.PAR_BOLETOSEMAILASSUNTO} set={setPar} onClick={() => abrirLoc('PAR_BOLETOSEMAILASSUNTO', 'ASSUNTOS')} onBlur={(e) => sairLoc('PAR_BOLETOSEMAILASSUNTO', 'ASSUNTOS', e)}/>
                            <PettFieldText size="col-lg-5 col-md-4 col-9" label="ASSUNTO DO E-MAIL DO BOLETO" name="DESC_PAR_BOLETOSEMAILASSUNTO" value={par.DESC_PAR_BOLETOSEMAILASSUNTO ?? ''} readOnly disabled/>
                            <PettFieldLoc size="col-lg-1 col-md-2 col-3" label="ASSUNTO" name="PAR_BOLETOSZAPASSUNTO" value={par.PAR_BOLETOSZAPASSUNTO} set={setPar} onClick={() => abrirLoc('PAR_BOLETOSZAPASSUNTO', 'ASSUNTOS')} onBlur={(e) => sairLoc('PAR_BOLETOSZAPASSUNTO', 'ASSUNTOS', e)}/>
                            <PettFieldText size="col-lg-5 col-md-4 col-9" label="ASSUNTO DO WHATSAPP DO BOLETO" name="DESC_PAR_BOLETOSZAPASSUNTO" value={par.DESC_PAR_BOLETOSZAPASSUNTO ?? ''} readOnly disabled/>
                        </div>
                        <div className="row g-1 mb-1">
                            <PettFieldLoc size="col-lg-1 col-md-2 col-3" label="ASSUNTO" name="PAR_RECIBOSEMAILASSUNTO" value={par.PAR_RECIBOSEMAILASSUNTO} set={setPar} onClick={() => abrirLoc('PAR_RECIBOSEMAILASSUNTO', 'ASSUNTOS')} onBlur={(e) => sairLoc('PAR_RECIBOSEMAILASSUNTO', 'ASSUNTOS', e)}/>
                            <PettFieldText size="col-lg-5 col-md-4 col-9" label="ASSUNTO DO E-MAIL DO RECIBO" name="DESC_PAR_RECIBOSEMAILASSUNTO" value={par.DESC_PAR_RECIBOSEMAILASSUNTO ?? ''} readOnly disabled/>
                        </div>
                    </PettDrawerItem>

                    <PettDrawerItem header="GNRE">
                        <div className="row g-1 mb-1">
                            <PettFieldDrop size="col-lg-2 col-md-4 col-6" label="TIPO AMBIENTE" name="PAR_TIPOAMBIENTEGNRE" value={par.PAR_TIPOAMBIENTEGNRE ?? ''} set={setPar} options={selectAmbientes}/>
                            <PettFieldText size="col-lg-2 col-md-4 col-6" label="SIGLA WS" name="PAR_SIGLAWSGNRE" value={par.PAR_SIGLAWSGNRE ?? ''} set={setPar} length={2}/>
                            <PettFieldText size="col-lg-3 col-md-4 col-12" label="CONVÊNIO" name="PAR_GNRECONVENIO" value={par.PAR_GNRECONVENIO ?? ''} set={setPar}/>
                            <PettFieldDrop size="col-lg-5 col-md-12 col-12" label="RECEITA" name="PAR_GNRERECEITA" value={par.PAR_GNRERECEITA ?? ''} set={setPar} options={selectGnreReceita}/>
                        </div>
                    </PettDrawerItem>

                    <PettDrawerItem header="NF-e">
                        <div className="row g-1 mb-1">
                            <PettFieldDrop size="col-lg-2 col-md-3 col-6" label="VERSÃO XML NFE" name="PAR_VERSAOXML" value={par.PAR_VERSAOXML ?? ''} set={setPar} options={selectVersaoNfe}/>
                            <PettFieldDrop size="col-lg-2 col-md-3 col-6" label="TIPO AMBIENTE" name="PAR_TIPOAMBIENTE" value={par.PAR_TIPOAMBIENTE ?? ''} set={setPar} options={selectAmbientes}/>
                            <PettFieldText size="col-lg-2 col-md-3 col-6" label="SIGLA WS" name="PAR_SIGLAWS" value={par.PAR_SIGLAWS ?? ''} set={setPar} length={4}/>
                            <PettFieldText size="col-lg-2 col-md-3 col-6" label="SIGLA UF" name="PAR_SIGLAUF" value={par.PAR_SIGLAUF ?? ''} set={setPar} length={2}/>
                            <PettFieldText size="col-lg-4 col-md-12 col-12" label="LICENÇA DLL" name="PAR_LICENCADLL" value={par.PAR_LICENCADLL ?? ''} set={setPar} upper={false}/>
                        </div>
                        <div className="row g-1 mb-1">
                            <PettFieldText size="col-lg-2 col-md-3 col-6" label="MODELO NFE" name="PAR_NFEMODELO" value={par.PAR_NFEMODELO ?? ''} set={setPar} keyfilter="int"/>
                            <PettFieldText size="col-lg-2 col-md-3 col-6" label="SÉRIE NFE" name="PAR_NFESERIE" value={par.PAR_NFESERIE ?? ''} set={setPar} keyfilter="int"/>
                            <PettFieldDrop size="col-lg-4 col-md-6 col-12" label="TIPO DE CONSUMIDOR PADRÃO" name="PAR_NFETIPOCONSUMIDOR" value={par.PAR_NFETIPOCONSUMIDOR ?? ''} set={setPar} options={selectTipoConsumidor}/>
                            <PettFieldDrop size="col-lg-4 col-md-12 col-12" label="TIPO DE ATENDIMENTO PADRÃO" name="PAR_NFETIPOATENDIMENTO" value={par.PAR_NFETIPOATENDIMENTO ?? ''} set={setPar} options={selectTipoAtendimento}/>
                        </div>
                        <div className="row g-1 mb-1">
                            <PettFieldDrop size="col-lg-6 col-md-12 col-12" label="INTERMEDIADOR" name="PAR_INTERMEDIADOR" value={par.PAR_INTERMEDIADOR ?? ''} set={setPar} options={selectIntermediador}/>
                            <PettFieldText size="col-lg-3 col-md-6 col-12" label="INTERM. CNPJ" name="PAR_INTERMEDIADORCNPJ" value={par.PAR_INTERMEDIADORCNPJ ?? ''} set={setPar} keyfilter="int"/>
                            <PettFieldText size="col-lg-3 col-md-6 col-12" label="INTERM. CAD" name="PAR_INTERMEDIADORCAD" value={par.PAR_INTERMEDIADORCAD ?? ''} set={setPar}/>
                        </div>
                        <div className="row g-1 mb-1">
                            <PettFieldDrop size="col-lg-3 col-md-4 col-sm-6" label="NOME FANTASIA NAS OBS. DO DANFE?" name="PAR_IMPRIMIRNOMEFANTASIA" value={par.PAR_IMPRIMIRNOMEFANTASIA ?? ''} set={setPar} options={selectSimNao}/>
                            <PettFieldDrop size="col-lg-3 col-md-4 col-sm-6" label="FORMA DE PAGTO NAS OBS. DO DANFE?" name="PAR_IMPRIMIRCONDICAO" value={par.PAR_IMPRIMIRCONDICAO ?? ''} set={setPar} options={selectSimNao}/>
                            <PettFieldDrop size="col-lg-3 col-md-4 col-sm-6" label="PEDIDO DO CLIENTE NAS OBS. DO DANFE?" name="PAR_IMPRIMIRNUMPEDIDO" value={par.PAR_IMPRIMIRNUMPEDIDO ?? ''} set={setPar} options={selectSimNao}/>
                            <PettFieldDrop size="col-lg-3 col-md-4 col-sm-6" label="CONTAS A RECEBER NO XML?" name="PAR_INFOCOBRANCAXML" value={par.PAR_INFOCOBRANCAXML ?? ''} set={setPar} options={selectSimNao}/>
                        </div>
                        <div className="row g-1 mb-1">
                            <PettFieldDrop size="col-lg-3 col-md-4 col-sm-6" label="CÓDIGO DO FABRICANTE NO XML E DANFE?" name="PAR_USARCODIGOFAB" value={par.PAR_USARCODIGOFAB ?? ''} set={setPar} options={selectSimNao}/>
                            <PettFieldDrop size="col-lg-3 col-md-4 col-sm-6" label="NOTA CONFORME A REFORMA TRIBUTÁRIA?" name="PAR_REFORMATRIBUTARIA" value={par.PAR_REFORMATRIBUTARIA ?? ''} set={setPar} options={selectSimNao}/>
                            <PettFieldText size="col-lg-3 col-md-4 col-sm-6" label="ID. CSRT" name="PAR_CSRTID" value={par.PAR_CSRTID ?? ''} set={setPar} keyfilter="int"/>
                            <PettFieldText size="col-lg-3 col-md-4 col-sm-6" label="CSRT" name="PAR_CSRT" value={par.PAR_CSRT ?? ''} set={setPar} upper={false}/>
                        </div>
                        <h6 className="mt-3">Envio</h6>
                        <div className="row g-1 mb-1">
                            <PettFieldDrop size="col-lg-3 col-md-4 col-sm-6" label="E-MAIL AUTOMÁTICO AO AUTORIZAR?" name="PAR_NFEEMAILAUTOMATICO" value={par.PAR_NFEEMAILAUTOMATICO ?? ''} set={setPar} options={selectSimNao}/>
                            <PettFieldDrop size="col-lg-3 col-md-4 col-sm-6" label="ENVIAR TAMBÉM À TRANSPORTADORA?" name="PAR_NFEEMAILTRANSP" value={par.PAR_NFEEMAILTRANSP ?? ''} set={setPar} options={selectSimNao}/>
                            <PettFieldText size="col-lg-6 col-md-4 col-12" label="ENVIAR CÓPIA DOS E-MAILS PARA" name="PAR_NFEEMAILBCC" value={par.PAR_NFEEMAILBCC ?? ''} set={setPar} upper={false}/>
                        </div>
                        <div className="row g-1 mb-1">
                            <PettFieldLoc size="col-lg-1 col-md-2 col-3" label="ASSUNTO" name="PAR_NFEEMAILASSUNTO" value={par.PAR_NFEEMAILASSUNTO} set={setPar} onClick={() => abrirLoc('PAR_NFEEMAILASSUNTO', 'ASSUNTOS')} onBlur={(e) => sairLoc('PAR_NFEEMAILASSUNTO', 'ASSUNTOS', e)}/>
                            <PettFieldText size="col-lg-5 col-md-4 col-9" label="ASSUNTO DO E-MAIL DA NFE" name="DESC_PAR_NFEEMAILASSUNTO" value={par.DESC_PAR_NFEEMAILASSUNTO ?? ''} readOnly disabled/>
                            <PettFieldLoc size="col-lg-1 col-md-2 col-3" label="ASSUNTO" name="PAR_NFEZAPASSUNTO" value={par.PAR_NFEZAPASSUNTO} set={setPar} onClick={() => abrirLoc('PAR_NFEZAPASSUNTO', 'ASSUNTOS')} onBlur={(e) => sairLoc('PAR_NFEZAPASSUNTO', 'ASSUNTOS', e)}/>
                            <PettFieldText size="col-lg-5 col-md-4 col-9" label="ASSUNTO DO WHATSAPP DA NFE" name="DESC_PAR_NFEZAPASSUNTO" value={par.DESC_PAR_NFEZAPASSUNTO ?? ''} readOnly disabled/>
                        </div>
                        <div className="row g-1 mb-1">
                            <PettFieldLoc size="col-lg-1 col-md-2 col-3" label="ASSUNTO" name="PAR_NFECCEEMAILASSUNTO" value={par.PAR_NFECCEEMAILASSUNTO} set={setPar} onClick={() => abrirLoc('PAR_NFECCEEMAILASSUNTO', 'ASSUNTOS')} onBlur={(e) => sairLoc('PAR_NFECCEEMAILASSUNTO', 'ASSUNTOS', e)}/>
                            <PettFieldText size="col-lg-5 col-md-4 col-9" label="ASSUNTO DO E-MAIL DA CCE" name="DESC_PAR_NFECCEEMAILASSUNTO" value={par.DESC_PAR_NFECCEEMAILASSUNTO ?? ''} readOnly disabled/>
                        </div>
                        <h6 className="mt-3">Contingência</h6>
                        <div className="row g-1 mb-1">
                            <PettFieldDrop size="col-lg-4 col-md-12 col-12" label="TIPO EMISSÃO" name="PAR_NFETIPOEMISSAO" value={par.PAR_NFETIPOEMISSAO ?? ''} set={setPar} options={selectTipoEmissaoNfe}/>
                            <PettFieldDate size="col-lg-2 col-md-3 col-6" label="DATA ENTRADA" name="PAR_NFECONTINGENCIADATA" value={par.PAR_NFECONTINGENCIADATA ?? ''} set={setPar}/>
                            <PettFieldMask size="col-lg-2 col-md-3 col-6" label="HORA ENTRADA" name="PAR_NFECONTINGENCIAHORA" mask="99:99:99" value={par.PAR_NFECONTINGENCIAHORA ?? ''} set={setPar}/>
                            <PettFieldText size="col-lg-4 col-md-6 col-12" label="JUSTIFICATIVA" name="PAR_NFECONTINGENCIAJUST" value={par.PAR_NFECONTINGENCIAJUST ?? ''} set={setPar}/>
                        </div>
                    </PettDrawerItem>

                    <PettDrawerItem header="NFC-e">
                        <div className="row g-1 mb-1">
                            <PettFieldDrop size="col-lg-2 col-md-4 col-12" label="TIPO AMBIENTE" name="PAR_TIPOAMBIENTENFCE" value={par.PAR_TIPOAMBIENTENFCE ?? ''} set={setPar} options={selectAmbientes}/>
                            <PettFieldText size="col-lg-2 col-md-4 col-6" label="MODELO NFCE" name="PAR_NFCEMODELO" value={par.PAR_NFCEMODELO ?? ''} set={setPar} keyfilter="int"/>
                            <PettFieldText size="col-lg-2 col-md-4 col-6" label="SÉRIE NFCE" name="PAR_NFCESERIE" value={par.PAR_NFCESERIE ?? ''} set={setPar} keyfilter="int"/>
                            <PettFieldText size="col-lg-3 col-md-6 col-6" label="TEMPO DE ESPERA NO ENVIO" name="PAR_NFCETIMEOUT" value={par.PAR_NFCETIMEOUT ?? ''} set={setPar} keyfilter="int"/>
                            <PettFieldText size="col-lg-3 col-md-6 col-6" label="TEMPO DA MENSAGEM (SEG.)" name="PAR_NFCETEMPOMSG" value={par.PAR_NFCETEMPOMSG ?? ''} set={setPar} keyfilter="int"/>
                        </div>
                        <div className="row g-1 mb-1">
                            <PettFieldText size="col-lg-3 col-md-4 col-sm-6" label="CÓDIGO CSC" name="PAR_NFCECSC" value={par.PAR_NFCECSC ?? ''} set={setPar} upper={false}/>
                            <PettFieldText size="col-lg-3 col-md-4 col-sm-6" label="IDENTIFICADOR CSC" name="PAR_NFCECSCID" value={par.PAR_NFCECSCID ?? ''} set={setPar} upper={false}/>
                            <PettFieldText size="col-lg-3 col-md-4 col-sm-6" label="CÓDIGO CSC HOMOLOGAÇÃO" name="PAR_NFCECSCHOMOLOGACAO" value={par.PAR_NFCECSCHOMOLOGACAO ?? ''} set={setPar} upper={false}/>
                            <PettFieldText size="col-lg-3 col-md-4 col-sm-6" label="IDENTIFICADOR CSC HOMOLOGAÇÃO" name="PAR_NFCECSCIDHOMOLOGACAO" value={par.PAR_NFCECSCIDHOMOLOGACAO ?? ''} set={setPar} upper={false}/>
                        </div>
                        <div className="row g-1 mb-1">
                            <PettFieldDrop size="col-lg-3 col-md-4 col-sm-6" label="TIPO IMPRESSÃO DANFCE" name="PAR_NFCETIPODANFCE" value={par.PAR_NFCETIPODANFCE ?? ''} set={setPar} options={selectTipoDanfce}/>
                            <PettFieldDrop size="col-lg-3 col-md-4 col-sm-6" label="IMPRIMIR LOGOMARCA?" name="PAR_NFCEIMPRIMIRLOGO" value={par.PAR_NFCEIMPRIMIRLOGO ?? ''} set={setPar} options={selectSimNao}/>
                            <PettFieldDrop size="col-lg-3 col-md-4 col-sm-6" label="IMPRIMIR DEPOIS DE AUTORIZADA?" name="PAR_NFCEIMPRIMIR" value={par.PAR_NFCEIMPRIMIR ?? ''} set={setPar} options={selectSimNao}/>
                        </div>
                        <h6 className="mt-3">Contingência</h6>
                        <div className="row g-1 mb-1">
                            <PettFieldDrop size="col-lg-4 col-md-12 col-12" label="TIPO EMISSÃO" name="PAR_NFCETIPOEMISSAO" value={par.PAR_NFCETIPOEMISSAO ?? ''} set={setPar} options={selectTipoEmissaoNfe}/>
                            <PettFieldDate size="col-lg-2 col-md-3 col-6" label="DATA ENTRADA" name="PAR_NFCECONTINGENCIADATA" value={par.PAR_NFCECONTINGENCIADATA ?? ''} set={setPar}/>
                            <PettFieldMask size="col-lg-2 col-md-3 col-6" label="HORA ENTRADA" name="PAR_NFCECONTINGENCIAHORA" mask="99:99:99" value={par.PAR_NFCECONTINGENCIAHORA ?? ''} set={setPar}/>
                            <PettFieldText size="col-lg-4 col-md-6 col-12" label="JUSTIFICATIVA" name="PAR_NFCECONTINGENCIAJUST" value={par.PAR_NFCECONTINGENCIAJUST ?? ''} set={setPar}/>
                        </div>
                    </PettDrawerItem>

                    <PettDrawerItem header="NFS-e">
                        <div className="row g-1 mb-1">
                            <PettFieldDrop size="col-lg-2 col-md-4 col-12" label="TIPO AMBIENTE" name="PAR_TIPOAMBIENTENFSE" value={par.PAR_TIPOAMBIENTENFSE ?? ''} set={setPar} options={selectAmbientes}/>
                            <PettFieldDrop size="col-lg-3 col-md-4 col-6" label="PROVEDOR" name="PAR_NFSEPROVEDOR" value={par.PAR_NFSEPROVEDOR ?? ''} set={setPar} options={selectProvedorNfse}/>
                            <PettFieldDrop size="col-lg-2 col-md-4 col-6" label="VERSÃO" name="PAR_NFSEVERSAO" value={par.PAR_NFSEVERSAO ?? ''} set={setPar} options={selectVersaoNfse}/>
                            <PettFieldText size="col-lg-1 col-md-4 col-6" label="TIMEOUT" name="PAR_NFSETIMEOUT" value={par.PAR_NFSETIMEOUT ?? ''} set={setPar} keyfilter="int"/>
                            <PettFieldText size="col-lg-2 col-md-4 col-6" label="SÉRIE PADRÃO" name="PAR_NFSESERIE" value={par.PAR_NFSESERIE ?? ''} set={setPar}/>
                            <PettFieldText size="col-lg-2 col-md-4 col-6" label="SERVIÇO PADRÃO" name="PAR_NFSESERVICO" value={par.PAR_NFSESERVICO ?? ''} set={setPar}/>
                        </div>
                        <div className="row g-1 mb-1">
                            <PettFieldDrop size="col-lg-3 col-md-4 col-sm-6" label="RETENÇÃO PADRÃO" name="PAR_NFSERETENCAO" value={par.PAR_NFSERETENCAO ?? ''} set={setPar} options={selectRetencaoIss}/>
                            <PettFieldDrop size="col-lg-3 col-md-4 col-sm-6" label="RESPONSÁVEL PELA RETENÇÃO" name="PAR_NFSERETENCAORESP" value={par.PAR_NFSERETENCAORESP ?? ''} set={setPar} options={selectRetencaoRespIss}/>
                            <PettFieldDrop size="col-lg-3 col-md-4 col-sm-6" label="E-MAIL AUTOMÁTICO AO AUTORIZAR?" name="PAR_NFSEEMAILAUTOMATICO" value={par.PAR_NFSEEMAILAUTOMATICO ?? ''} set={setPar} options={selectSimNao}/>
                        </div>
                        <div className="row g-1 mb-1">
                            <PettFieldDrop size="col-lg-3 col-md-4 col-sm-6" label="SSL LIB" name="PAR_LIBSSL" value={par.PAR_LIBSSL ?? ''} set={setPar} options={selectLibSsl}/>
                            <PettFieldDrop size="col-lg-3 col-md-4 col-sm-6" label="CRYPTO LIB" name="PAR_LIBCRYPT" value={par.PAR_LIBCRYPT ?? ''} set={setPar} options={selectLibCrypt}/>
                            <PettFieldDrop size="col-lg-3 col-md-4 col-sm-6" label="HTTP LIB" name="PAR_LIBHTTP" value={par.PAR_LIBHTTP ?? ''} set={setPar} options={selectLibHttp}/>
                            <PettFieldDrop size="col-lg-3 col-md-4 col-sm-6" label="XMLSIGN LIB" name="PAR_LIBXMLSIGN" value={par.PAR_LIBXMLSIGN ?? ''} set={setPar} options={selectLibXmlSign}/>
                        </div>
                        <div className="row g-1 mb-1">
                            <PettFieldLoc size="col-lg-1 col-md-2 col-3" label="ASSUNTO" name="PAR_NFSEEMAILASSUNTO" value={par.PAR_NFSEEMAILASSUNTO} set={setPar} onClick={() => abrirLoc('PAR_NFSEEMAILASSUNTO', 'ASSUNTOS')} onBlur={(e) => sairLoc('PAR_NFSEEMAILASSUNTO', 'ASSUNTOS', e)}/>
                            <PettFieldText size="col-lg-5 col-md-4 col-9" label="ASSUNTO DO E-MAIL DA NFSE" name="DESC_PAR_NFSEEMAILASSUNTO" value={par.DESC_PAR_NFSEEMAILASSUNTO ?? ''} readOnly disabled/>
                            <PettFieldLoc size="col-lg-1 col-md-2 col-3" label="ASSUNTO" name="PAR_NFSEZAPASSUNTO" value={par.PAR_NFSEZAPASSUNTO} set={setPar} onClick={() => abrirLoc('PAR_NFSEZAPASSUNTO', 'ASSUNTOS')} onBlur={(e) => sairLoc('PAR_NFSEZAPASSUNTO', 'ASSUNTOS', e)}/>
                            <PettFieldText size="col-lg-5 col-md-4 col-9" label="ASSUNTO DO WHATSAPP DA NFSE" name="DESC_PAR_NFSEZAPASSUNTO" value={par.DESC_PAR_NFSEZAPASSUNTO ?? ''} readOnly disabled/>
                        </div>
                        <div className="row g-1 mb-1">
                            <PettFieldTextArea size="col-12" label="INFORMAÇÕES ADICIONAIS FISCO" name="PAR_NFSEINFOADICIONAIS" value={par.PAR_NFSEINFOADICIONAIS ?? ''} set={setPar} rows={4} upper={false}/>
                        </div>
                    </PettDrawerItem>

                    <PettDrawerItem header="Ordem de Produção">
                        <div className="row g-1 mb-1">
                            <PettFieldText size="col-lg-3 col-md-4 col-sm-6" label="DATA DE PREVISÃO PARA QUANTOS DIAS" name="PAR_PRODUCAODTPREVISAO" value={par.PAR_PRODUCAODTPREVISAO ?? ''} set={setPar} keyfilter="int"/>
                        </div>
                    </PettDrawerItem>

                    <PettDrawerItem header="Ordens de Serviços">
                        <div className="row g-1 mb-1">
                            <PettFieldText size="col-lg-3 col-md-4 col-sm-6" label="DATA DE PREVISÃO PARA QUANTOS DIAS" name="PAR_SERVICOSDTPREVISAO" value={par.PAR_SERVICOSDTPREVISAO ?? ''} set={setPar} keyfilter="int"/>
                            <PettFieldText size="col-lg-3 col-md-4 col-sm-6" label="MÁSCARA DO CAMPO SÉRIE" name="PAR_SERVICOSSERIEMASK" value={par.PAR_SERVICOSSERIEMASK ?? ''} set={setPar} upper={false}/>
                            <PettFieldDrop size="col-lg-3 col-md-4 col-sm-6" label="IMPRIMIR O.S. IMPRIME" name="PAR_SERVICOSPRINTPADRAO" value={par.PAR_SERVICOSPRINTPADRAO ?? ''} set={setPar} options={selectServicosPrint}/>
                            <PettFieldDrop size="col-lg-3 col-md-4 col-sm-6" label="O.S. COM EQUIPAMENTO DE OUTRO CLIENTE?" name="PAR_SERVICOSCLIENTEDIFERENTE" value={par.PAR_SERVICOSCLIENTEDIFERENTE ?? ''} set={setPar} options={selectSimNao}/>
                        </div>
                        <div className="row g-1 mb-1">
                            <PettFieldLoc size="col-lg-1 col-md-2 col-3" label="CFOP" name="PAR_CFOPSERVICOPADRAO" value={par.PAR_CFOPSERVICOPADRAO} set={setPar} onClick={() => abrirLoc('PAR_CFOPSERVICOPADRAO', 'NATUREZAS')} onBlur={(e) => sairLoc('PAR_CFOPSERVICOPADRAO', 'NATUREZAS', e)}/>
                            <PettFieldText size="col-lg-5 col-md-4 col-9" label="DESCRIÇÃO CFOP PADRÃO" name="DESC_PAR_CFOPSERVICOPADRAO" value={par.DESC_PAR_CFOPSERVICOPADRAO ?? ''} readOnly disabled/>
                            <PettFieldLoc size="col-lg-1 col-md-2 col-3" label="ASSUNTO" name="PAR_SERVICOSEMAILASSUNTO" value={par.PAR_SERVICOSEMAILASSUNTO} set={setPar} onClick={() => abrirLoc('PAR_SERVICOSEMAILASSUNTO', 'ASSUNTOS')} onBlur={(e) => sairLoc('PAR_SERVICOSEMAILASSUNTO', 'ASSUNTOS', e)}/>
                            <PettFieldText size="col-lg-5 col-md-4 col-9" label="ASSUNTO DO E-MAIL DA O.S." name="DESC_PAR_SERVICOSEMAILASSUNTO" value={par.DESC_PAR_SERVICOSEMAILASSUNTO ?? ''} readOnly disabled/>
                        </div>
                        <h6 className="mt-3">API Brasil</h6>
                        <div className="row g-1 mb-1">
                            <PettFieldText size="col-lg-3 col-md-4 col-sm-6" label="USUÁRIO" name="PAR_APIBRASILLOGIN" value={par.PAR_APIBRASILLOGIN ?? ''} set={setPar} upper={false}/>
                            <PettFieldPass size="col-lg-3 col-md-4 col-sm-6" label={par.APIBRASILSENHA==='S' ? 'SENHA (VAZIA MANTÉM A ATUAL)' : 'SENHA'} name="PAR_APIBRASILSENHA" value={par.PAR_APIBRASILSENHA ?? ''} set={setPar}/>
                            <PettFieldText size="col-lg-3 col-md-4 col-sm-6" label="DEVICE TOKEN" name="PAR_APIBRASILDEVICETOKEN" value={par.PAR_APIBRASILDEVICETOKEN ?? ''} set={setPar} upper={false}/>
                            <PettFieldText size="col-lg-3 col-md-4 col-sm-6" label="URL ENDPOINT BASE" name="PAR_APIBRASILPLACA" value={par.PAR_APIBRASILPLACA ?? ''} set={setPar} upper={false}/>
                        </div>
                    </PettDrawerItem>

                    <PettDrawerItem header="Produtos">
                        <div className="row g-1 mb-1">
                            <PettFieldDrop size="col-lg-3 col-md-4 col-sm-6" label="USAR MARKUP NO PREÇO DE VENDA?" name="PAR_USARMARKUP" value={par.PAR_USARMARKUP ?? ''} set={setPar} options={selectSimNao}/>
                            <PettFieldFloat size="col-lg-3 col-md-4 col-sm-6" label="MARGEM DE LUCRO PADRÃO" name="PAR_MARGEMPADRAO" value={par.PAR_MARGEMPADRAO ?? ''} set={setPar}/>
                            <PettFieldFloat size="col-lg-3 col-md-4 col-sm-6" label="DESCONTO MÁXIMO PADRÃO" name="PAR_DESCMAXPADRAO" value={par.PAR_DESCMAXPADRAO ?? ''} set={setPar}/>
                            <PettFieldDrop size="col-lg-3 col-md-4 col-sm-6" label="PREÇOS NO LOCALIZAR PRODUTOS?" name="PAR_LOCPRODUTOSPRECOS" value={par.PAR_LOCPRODUTOSPRECOS ?? ''} set={setPar} options={selectSimNao}/>
                        </div>
                        <div className="row g-1 mb-1">
                            <PettFieldLoc size="col-lg-1 col-md-2 col-3" label="FAMÍLIA" name="PAR_PROFAMILIA" value={par.PAR_PROFAMILIA} set={setPar} onClick={() => abrirLoc('PAR_PROFAMILIA', 'FAMILIAS')} onBlur={(e) => sairLoc('PAR_PROFAMILIA', 'FAMILIAS', e)}/>
                            <PettFieldText size="col-lg-5 col-md-4 col-9" label="DESCRIÇÃO FAMÍLIA" name="DESC_PAR_PROFAMILIA" value={par.DESC_PAR_PROFAMILIA ?? ''} readOnly disabled/>
                            <PettFieldLoc size="col-lg-1 col-md-2 col-3" label="GRUPO" name="PAR_PROGRUPO" value={par.PAR_PROGRUPO} set={setPar} onClick={() => abrirLoc('PAR_PROGRUPO', 'GRUPOS')} onBlur={(e) => sairLoc('PAR_PROGRUPO', 'GRUPOS', e)}/>
                            <PettFieldText size="col-lg-5 col-md-4 col-9" label="DESCRIÇÃO GRUPO" name="DESC_PAR_PROGRUPO" value={par.DESC_PAR_PROGRUPO ?? ''} readOnly disabled/>
                        </div>
                        <div className="row g-1 mb-1">
                            <PettFieldLoc size="col-lg-1 col-md-2 col-3" label="MARCA" name="PAR_PROMARCA" value={par.PAR_PROMARCA} set={setPar} onClick={() => abrirLoc('PAR_PROMARCA', 'MARCAS')} onBlur={(e) => sairLoc('PAR_PROMARCA', 'MARCAS', e)}/>
                            <PettFieldText size="col-lg-5 col-md-4 col-9" label="DESCRIÇÃO MARCA" name="DESC_PAR_PROMARCA" value={par.DESC_PAR_PROMARCA ?? ''} readOnly disabled/>
                            <PettFieldLoc size="col-lg-1 col-md-2 col-3" label="FORNECEDOR" name="PAR_PROFORNECEDOR" value={par.PAR_PROFORNECEDOR} set={setPar} onClick={() => abrirLoc('PAR_PROFORNECEDOR', 'FORNECEDORES')} onBlur={(e) => sairLoc('PAR_PROFORNECEDOR', 'FORNECEDORES', e)}/>
                            <PettFieldText size="col-lg-5 col-md-4 col-9" label="NOME FORNECEDOR" name="DESC_PAR_PROFORNECEDOR" value={par.DESC_PAR_PROFORNECEDOR ?? ''} readOnly disabled/>
                        </div>
                        <div className="row g-1 mb-1">
                            <PettFieldLoc size="col-lg-1 col-md-2 col-3" label="UNIDADE" name="PAR_PROUNIDADE" value={par.PAR_PROUNIDADE} set={setPar} keyfilter="alfa" length={3} onClick={() => abrirLoc('PAR_PROUNIDADE', 'UNIDADES')} onBlur={(e) => sairLoc('PAR_PROUNIDADE', 'UNIDADES', e)}/>
                            <PettFieldText size="col-lg-5 col-md-4 col-9" label="DESCRIÇÃO UNIDADE" name="DESC_PAR_PROUNIDADE" value={par.DESC_PAR_PROUNIDADE ?? ''} readOnly disabled/>
                            <PettFieldLoc size="col-lg-1 col-md-2 col-3" label="REGRA FISCAL" name="PAR_REGRAFISCALPADRAO" value={par.PAR_REGRAFISCALPADRAO} set={setPar} onClick={() => abrirLoc('PAR_REGRAFISCALPADRAO', 'REGRASFISCAIS')} onBlur={(e) => sairLoc('PAR_REGRAFISCALPADRAO', 'REGRASFISCAIS', e)}/>
                            <PettFieldText size="col-lg-5 col-md-4 col-9" label="DESCRIÇÃO REGRA FISCAL" name="DESC_PAR_REGRAFISCALPADRAO" value={par.DESC_PAR_REGRAFISCALPADRAO ?? ''} readOnly disabled/>
                        </div>
                        <h6 className="mt-3">Fiscal</h6>
                        <div className="row g-1 mb-1">
                            <PettFieldLoc size="col-lg-1 col-md-2 col-3" label="CLASS. FISCAL" name="PAR_CLASSFISCALPADRAO" value={par.PAR_CLASSFISCALPADRAO} set={setPar} onClick={() => abrirLoc('PAR_CLASSFISCALPADRAO', 'CLASSFISCAL')} onBlur={(e) => sairLoc('PAR_CLASSFISCALPADRAO', 'CLASSFISCAL', e)}/>
                            <PettFieldText size="col-lg-5 col-md-4 col-9" label="DESCRIÇÃO CLASSIFICAÇÃO FISCAL" name="DESC_PAR_CLASSFISCALPADRAO" value={par.DESC_PAR_CLASSFISCALPADRAO ?? ''} readOnly disabled/>
                            <PettFieldLoc size="col-lg-1 col-md-2 col-3" label="CST ICMS" name="PAR_CSTICMSPADRAO" value={par.PAR_CSTICMSPADRAO} set={setPar} onClick={() => abrirLoc('PAR_CSTICMSPADRAO', 'ICMS')} onBlur={(e) => sairLoc('PAR_CSTICMSPADRAO', 'ICMS', e)}/>
                            <PettFieldText size="col-lg-5 col-md-4 col-9" label="DESCRIÇÃO CST ICMS" name="DESC_PAR_CSTICMSPADRAO" value={par.DESC_PAR_CSTICMSPADRAO ?? ''} readOnly disabled/>
                        </div>
                        <div className="row g-1 mb-1">
                            <PettFieldLoc size="col-lg-1 col-md-2 col-3" label="CST IPI" name="PAR_CSTIPIPADRAO" value={par.PAR_CSTIPIPADRAO} set={setPar} onClick={() => abrirLoc('PAR_CSTIPIPADRAO', 'IPI')} onBlur={(e) => sairLoc('PAR_CSTIPIPADRAO', 'IPI', e)}/>
                            <PettFieldText size="col-lg-5 col-md-4 col-9" label="DESCRIÇÃO CST IPI" name="DESC_PAR_CSTIPIPADRAO" value={par.DESC_PAR_CSTIPIPADRAO ?? ''} readOnly disabled/>
                            <PettFieldText size="col-lg-3 col-md-4 col-sm-6" label="ENQUADRAMENTO IPI" name="PAR_ENQUADRAMENTOIPI" value={par.PAR_ENQUADRAMENTOIPI ?? ''} set={setPar} keyfilter="int"/>
                        </div>
                        <div className="row g-1 mb-1">
                            <PettFieldLoc size="col-lg-1 col-md-2 col-3" label="CST PIS" name="PAR_CSTPISPADRAO" value={par.PAR_CSTPISPADRAO} set={setPar} onClick={() => abrirLoc('PAR_CSTPISPADRAO', 'PISCOFINS')} onBlur={(e) => sairLoc('PAR_CSTPISPADRAO', 'PISCOFINS', e)}/>
                            <PettFieldText size="col-lg-5 col-md-4 col-9" label="DESCRIÇÃO CST PIS" name="DESC_PAR_CSTPISPADRAO" value={par.DESC_PAR_CSTPISPADRAO ?? ''} readOnly disabled/>
                            <PettFieldLoc size="col-lg-1 col-md-2 col-3" label="CST COFINS" name="PAR_CSTCOFINSPADRAO" value={par.PAR_CSTCOFINSPADRAO} set={setPar} onClick={() => abrirLoc('PAR_CSTCOFINSPADRAO', 'PISCOFINS')} onBlur={(e) => sairLoc('PAR_CSTCOFINSPADRAO', 'PISCOFINS', e)}/>
                            <PettFieldText size="col-lg-5 col-md-4 col-9" label="DESCRIÇÃO CST COFINS" name="DESC_PAR_CSTCOFINSPADRAO" value={par.DESC_PAR_CSTCOFINSPADRAO ?? ''} readOnly disabled/>
                        </div>
                        <div className="row g-1 mb-1">
                            <PettFieldLoc size="col-lg-1 col-md-2 col-3" label="ETIQUETA" name="PAR_ETIQUETAMODELO1" value={par.PAR_ETIQUETAMODELO1} set={setPar} onClick={() => abrirLoc('PAR_ETIQUETAMODELO1', 'ETIQUETAS')} onBlur={(e) => sairLoc('PAR_ETIQUETAMODELO1', 'ETIQUETAS', e)}/>
                            <PettFieldText size="col-lg-5 col-md-4 col-9" label="ETIQUETA MODELO 01" name="DESC_PAR_ETIQUETAMODELO1" value={par.DESC_PAR_ETIQUETAMODELO1 ?? ''} readOnly disabled/>
                            <PettFieldLoc size="col-lg-1 col-md-2 col-3" label="ASSUNTO" name="PAR_PRODUTOSANEXOSEMAIL" value={par.PAR_PRODUTOSANEXOSEMAIL} set={setPar} onClick={() => abrirLoc('PAR_PRODUTOSANEXOSEMAIL', 'ASSUNTOS')} onBlur={(e) => sairLoc('PAR_PRODUTOSANEXOSEMAIL', 'ASSUNTOS', e)}/>
                            <PettFieldText size="col-lg-5 col-md-4 col-9" label="ASSUNTO DOS ANEXOS DO PRODUTO" name="DESC_PAR_PRODUTOSANEXOSEMAIL" value={par.DESC_PAR_PRODUTOSANEXOSEMAIL ?? ''} readOnly disabled/>
                        </div>
                        <h6 className="mt-3">Fotos</h6>
                        <div className="row g-1 mb-1">
                            <PettFieldText size="col-lg-2 col-md-3 col-6" label="FOTO GRANDE: LARGURA" name="PAR_HIGHWIDTH" value={par.PAR_HIGHWIDTH ?? ''} set={setPar} keyfilter="int"/>
                            <PettFieldText size="col-lg-2 col-md-3 col-6" label="FOTO GRANDE: ALTURA" name="PAR_HIGHHEIGHT" value={par.PAR_HIGHHEIGHT ?? ''} set={setPar} keyfilter="int"/>
                            <PettFieldText size="col-lg-2 col-md-3 col-6" label="FOTO PEQUENA: LARGURA" name="PAR_LOWWIDTH" value={par.PAR_LOWWIDTH ?? ''} set={setPar} keyfilter="int"/>
                            <PettFieldText size="col-lg-2 col-md-3 col-6" label="FOTO PEQUENA: ALTURA" name="PAR_LOWHEIGHT" value={par.PAR_LOWHEIGHT ?? ''} set={setPar} keyfilter="int"/>
                            <PettFieldText size="col-lg-2 col-md-6 col-6" label="PASTA FOTO GRANDE" name="PAR_PASTAHIGH" value={par.PAR_PASTAHIGH ?? ''} set={setPar} upper={false}/>
                            <PettFieldText size="col-lg-2 col-md-6 col-6" label="PASTA FOTO PEQUENA" name="PAR_PASTALOW" value={par.PAR_PASTALOW ?? ''} set={setPar} upper={false}/>
                        </div>
                    </PettDrawerItem>

                    <PettDrawerItem header="Saúde">
                        <div className="row g-1 mb-1">
                            <PettFieldLoc size="col-lg-1 col-md-2 col-3" label="ASSUNTO" name="PAR_CONSULTASANEXOSEMAIL" value={par.PAR_CONSULTASANEXOSEMAIL} set={setPar} onClick={() => abrirLoc('PAR_CONSULTASANEXOSEMAIL', 'ASSUNTOS')} onBlur={(e) => sairLoc('PAR_CONSULTASANEXOSEMAIL', 'ASSUNTOS', e)}/>
                            <PettFieldText size="col-lg-5 col-md-4 col-9" label="ASSUNTO DOS ANEXOS DA CONSULTA" name="DESC_PAR_CONSULTASANEXOSEMAIL" value={par.DESC_PAR_CONSULTASANEXOSEMAIL ?? ''} readOnly disabled/>
                            <PettFieldText size="col-lg-3 col-md-4 col-sm-6" label="TEMPO PADRÃO DA CONSULTA (MIN.)" name="PAR_TEMPOPADRAO" value={par.PAR_TEMPOPADRAO ?? ''} set={setPar} keyfilter="int"/>
                        </div>
                    </PettDrawerItem>

                    <PettDrawerItem header="Televendas">
                        <div className="row g-1 mb-1">
                            <PettFieldText size="col-lg-4 col-md-6 col-12" label="PRÓXIMO CONTATO PARA QUANTOS DIAS" name="PAR_TELEVENDAPROXCONTATO" value={par.PAR_TELEVENDAPROXCONTATO ?? ''} set={setPar} keyfilter="int"/>
                        </div>
                        <h6 className="mt-3">Temperatura (quantos dias)</h6>
                        <div className="row g-1 mb-1">
                            <PettFieldText size="col-lg-2 col-md-4 col-6" label="SUPER QUENTE" name="PAR_TEMPERATURA1" value={par.PAR_TEMPERATURA1 ?? ''} set={setPar} keyfilter="int"/>
                            <PettFieldText size="col-lg-2 col-md-4 col-6" label="QUENTE" name="PAR_TEMPERATURA2" value={par.PAR_TEMPERATURA2 ?? ''} set={setPar} keyfilter="int"/>
                            <PettFieldText size="col-lg-2 col-md-4 col-6" label="MORNO" name="PAR_TEMPERATURA3" value={par.PAR_TEMPERATURA3 ?? ''} set={setPar} keyfilter="int"/>
                            <PettFieldText size="col-lg-2 col-md-4 col-6" label="FRIO" name="PAR_TEMPERATURA4" value={par.PAR_TEMPERATURA4 ?? ''} set={setPar} keyfilter="int"/>
                            <PettFieldText size="col-lg-2 col-md-4 col-6" label="SUPER FRIO" name="PAR_TEMPERATURA5" value={par.PAR_TEMPERATURA5 ?? ''} set={setPar} keyfilter="int"/>
                        </div>
                    </PettDrawerItem>

                    <PettDrawerItem header="Vendas">
                        <div className="row g-1 mb-1">
                            <PettFieldDrop size="col-lg-3 col-md-4 col-sm-6" label="MOVIMENTAÇÃO DO ESTOQUE PADRÃO" name="PAR_ESTOQUEESPADRAO" value={par.PAR_ESTOQUEESPADRAO ?? ''} set={setPar} options={selectEntradaSaida}/>
                            <PettFieldDrop size="col-lg-3 col-md-4 col-sm-6" label="COMISSÃO PELA % DO" name="PAR_COMISSAOPOR" value={par.PAR_COMISSAOPOR ?? ''} set={setPar} options={selectComissaoPor}/>
                            <PettFieldDrop size="col-lg-3 col-md-4 col-sm-6" label="TABELA DE PREÇO PADRÃO" name="PAR_TABELAPRECO" value={par.PAR_TABELAPRECO ?? ''} set={setPar} options={selectTabelaPreco}/>
                            <PettFieldDrop size="col-lg-3 col-md-4 col-sm-6" label="CÓDIGO NA VENDA EXPRESSA" name="PAR_TIPOCODIGOEXPRESSO" value={par.PAR_TIPOCODIGOEXPRESSO ?? ''} set={setPar} options={selectCodigoExpresso}/>
                        </div>
                        <div className="row g-1 mb-1">
                            <PettFieldDrop size="col-lg-3 col-md-4 col-sm-6" label="CALCULAR O PESO LÍQUIDO?" name="PAR_CALCULARPESOLIQUIDO" value={par.PAR_CALCULARPESOLIQUIDO ?? ''} set={setPar} options={selectSimNao}/>
                            <PettFieldDrop size="col-lg-3 col-md-4 col-sm-6" label="% DESCONTO PELO CADASTRO DO CLIENTE?" name="PAR_DESCONTOPORCLIENTE" value={par.PAR_DESCONTOPORCLIENTE ?? ''} set={setPar} options={selectSimNao}/>
                            <PettFieldDrop size="col-lg-3 col-md-4 col-sm-6" label="VENDA EXPEDIDA PELO VENDEDOR?" name="PAR_EXPEDIDOPORVENDEDOR" value={par.PAR_EXPEDIDOPORVENDEDOR ?? ''} set={setPar} options={selectSimNao}/>
                            <PettFieldDrop size="col-lg-3 col-md-4 col-sm-6" label="VENDER COM ESTOQUE ZERO/INSUFICIENTE?" name="PAR_VENDEESTOQUEZERO" value={par.PAR_VENDEESTOQUEZERO ?? ''} set={setPar} options={selectSimNao}/>
                        </div>
                        <div className="row g-1 mb-1">
                            <PettFieldDrop size="col-lg-3 col-md-4 col-sm-6" label="VENDER PRODUTOS COMPOSTOS?" name="PAR_VENDERCOMPOSTO" value={par.PAR_VENDERCOMPOSTO ?? ''} set={setPar} options={selectVenderComposto}/>
                            <PettFieldText size="col-lg-3 col-md-4 col-sm-6" label="COMPOSTO ATÉ O NÍVEL" name="PAR_QTDENIVEISCOMPOSTO" value={par.PAR_QTDENIVEISCOMPOSTO ?? ''} set={setPar} keyfilter="int"/>
                            <PettFieldText size="col-lg-3 col-md-4 col-sm-6" label="BLOQUEAR CLIENTE COM CONTAS VENCIDAS HÁ (DIAS)" name="PAR_BLOQUEARCLIENTEDIAS" value={par.PAR_BLOQUEARCLIENTEDIAS ?? ''} set={setPar} keyfilter="int"/>
                            <PettFieldFloat size="col-lg-3 col-md-4 col-sm-6" label="ALÍQ. CRÉDITO ICMS SIMPLES NACIONAL" name="PAR_CREDITOICMSSN" value={par.PAR_CREDITOICMSSN ?? ''} set={setPar}/>
                        </div>
                        <div className="row g-1 mb-1">
                            <PettFieldDrop size="col-lg-3 col-md-4 col-sm-6" label="USAR A CFOP DO PRODUTO NO ITEM?" name="PAR_CFOPPRODUTO" value={par.PAR_CFOPPRODUTO ?? ''} set={setPar} options={selectSimNao}/>
                            <PettFieldDrop size="col-lg-3 col-md-4 col-sm-6" label="ABRIR LOCALIZADOR AO INSERIR ITEM?" name="PAR_ABRIRLOCPRODUTOS" value={par.PAR_ABRIRLOCPRODUTOS ?? ''} set={setPar} options={selectSimNao}/>
                            <PettFieldDrop size="col-lg-3 col-md-4 col-sm-6" label="COBRAR A ST NA 1ª PARCELA?" name="PAR_STPRIMEIRAPARCELA" value={par.PAR_STPRIMEIRAPARCELA ?? ''} set={setPar} options={selectSimNao}/>
                            <PettFieldDrop size="col-lg-3 col-md-4 col-sm-6" label="COBRAR O FRETE NA 1ª PARCELA?" name="PAR_FRETEPRIMEIRAPARCELA" value={par.PAR_FRETEPRIMEIRAPARCELA ?? ''} set={setPar} options={selectSimNao}/>
                        </div>
                        <div className="row g-1 mb-1">
                            <PettFieldDrop size="col-lg-3 col-md-4 col-sm-6" label="CANHOTO DE ENTREGA NO PEDIDO?" name="PAR_IMPRIMIRCANHOTOPEDIDO" value={par.PAR_IMPRIMIRCANHOTOPEDIDO ?? ''} set={setPar} options={selectSimNao}/>
                            <PettFieldDrop size="col-lg-3 col-md-4 col-sm-6" label={'IMPRIMIR "SALDO DEVEDOR ACUMULADO"?'} name="PAR_IMPRIMIRSALDOAC" value={par.PAR_IMPRIMIRSALDOAC ?? ''} set={setPar} options={selectSimNao}/>
                            <PettFieldDrop size="col-lg-3 col-md-4 col-sm-6" label="CONTAS A RECEBER NA IMPRESSÃO?" name="PAR_IMPRIMIRRECEBER" value={par.PAR_IMPRIMIRRECEBER ?? ''} set={setPar} options={selectSimNao}/>
                        </div>
                        <div className="row g-1 mb-1">
                            <PettFieldText size="col-lg-3 col-md-4 col-sm-6" label="ESPÉCIE PADRÃO" name="PAR_ESPECIEPADRAO" value={par.PAR_ESPECIEPADRAO ?? ''} set={setPar}/>
                            <PettFieldText size="col-lg-3 col-md-4 col-sm-6" label="MARCA PADRÃO (VOLUMES)" name="PAR_MARCAPADRAO" value={par.PAR_MARCAPADRAO ?? ''} set={setPar}/>
                        </div>
                        <div className="row g-1 mb-1">
                            <PettFieldLoc size="col-lg-1 col-md-2 col-3" label="ALMOXARIF." name="PAR_ALMOXARIFADOPADRAO" value={par.PAR_ALMOXARIFADOPADRAO} set={setPar} onClick={() => abrirLoc('PAR_ALMOXARIFADOPADRAO', 'ALMOXARIFADOS')} onBlur={(e) => sairLoc('PAR_ALMOXARIFADOPADRAO', 'ALMOXARIFADOS', e)}/>
                            <PettFieldText size="col-lg-5 col-md-4 col-9" label="ALMOXARIFADO PADRÃO" name="DESC_PAR_ALMOXARIFADOPADRAO" value={par.DESC_PAR_ALMOXARIFADOPADRAO ?? ''} readOnly disabled/>
                            <PettFieldLoc size="col-lg-1 col-md-2 col-3" label="EXPEDIDOR" name="PAR_EXPEDIDOR" value={par.PAR_EXPEDIDOR} set={setPar} onClick={() => abrirLoc('PAR_EXPEDIDOR', 'VENDEDORES')} onBlur={(e) => sairLoc('PAR_EXPEDIDOR', 'VENDEDORES', e)}/>
                            <PettFieldText size="col-lg-5 col-md-4 col-9" label="EXPEDIDOR NA NFE" name="DESC_PAR_EXPEDIDOR" value={par.DESC_PAR_EXPEDIDOR ?? ''} readOnly disabled/>
                        </div>
                        <div className="row g-1 mb-1">
                            <PettFieldLoc size="col-lg-1 col-md-2 col-3" label="CFOP" name="PAR_CFOPPADRAO" value={par.PAR_CFOPPADRAO} set={setPar} onClick={() => abrirLoc('PAR_CFOPPADRAO', 'NATUREZAS')} onBlur={(e) => sairLoc('PAR_CFOPPADRAO', 'NATUREZAS', e)}/>
                            <PettFieldText size="col-lg-5 col-md-4 col-9" label="CFOP DENTRO DA UF" name="DESC_PAR_CFOPPADRAO" value={par.DESC_PAR_CFOPPADRAO ?? ''} readOnly disabled/>
                            <PettFieldLoc size="col-lg-1 col-md-2 col-3" label="CFOP" name="PAR_CFOPFORAPADRAO" value={par.PAR_CFOPFORAPADRAO} set={setPar} onClick={() => abrirLoc('PAR_CFOPFORAPADRAO', 'NATUREZAS')} onBlur={(e) => sairLoc('PAR_CFOPFORAPADRAO', 'NATUREZAS', e)}/>
                            <PettFieldText size="col-lg-5 col-md-4 col-9" label="CFOP FORA DA UF" name="DESC_PAR_CFOPFORAPADRAO" value={par.DESC_PAR_CFOPFORAPADRAO ?? ''} readOnly disabled/>
                        </div>
                        <div className="row g-1 mb-1">
                            <PettFieldLoc size="col-lg-1 col-md-2 col-3" label="PRODUTO" name="PAR_PRODUTOMAODEOBRA" value={par.PAR_PRODUTOMAODEOBRA} set={setPar} onClick={() => abrirLoc('PAR_PRODUTOMAODEOBRA', 'PRODUTOS')} onBlur={(e) => sairLoc('PAR_PRODUTOMAODEOBRA', 'PRODUTOS', e)}/>
                            <PettFieldText size="col-lg-5 col-md-4 col-9" label="PRODUTO DA MÃO-DE-OBRA" name="DESC_PAR_PRODUTOMAODEOBRA" value={par.DESC_PAR_PRODUTOMAODEOBRA ?? ''} readOnly disabled/>
                        </div>
                        <div className="row g-1 mb-1">
                            <PettFieldLoc size="col-lg-1 col-md-2 col-3" label="ETIQUETA" name="PAR_ETIQUETAEMBALAGEM" value={par.PAR_ETIQUETAEMBALAGEM} set={setPar} onClick={() => abrirLoc('PAR_ETIQUETAEMBALAGEM', 'ETIQUETAS')} onBlur={(e) => sairLoc('PAR_ETIQUETAEMBALAGEM', 'ETIQUETAS', e)}/>
                            <PettFieldText size="col-lg-5 col-md-4 col-9" label="ETIQUETA DE EMBALAGEM" name="DESC_PAR_ETIQUETAEMBALAGEM" value={par.DESC_PAR_ETIQUETAEMBALAGEM ?? ''} readOnly disabled/>
                            <PettFieldLoc size="col-lg-1 col-md-2 col-3" label="ETIQUETA" name="PAR_ETIQUETACONFERENCIA" value={par.PAR_ETIQUETACONFERENCIA} set={setPar} onClick={() => abrirLoc('PAR_ETIQUETACONFERENCIA', 'ETIQUETAS')} onBlur={(e) => sairLoc('PAR_ETIQUETACONFERENCIA', 'ETIQUETAS', e)}/>
                            <PettFieldText size="col-lg-5 col-md-4 col-9" label="ETIQUETA DE CONFERÊNCIA" name="DESC_PAR_ETIQUETACONFERENCIA" value={par.DESC_PAR_ETIQUETACONFERENCIA ?? ''} readOnly disabled/>
                        </div>
                        <div className="row g-1 mb-1">
                            <PettFieldLoc size="col-lg-1 col-md-2 col-3" label="ASSUNTO" name="PAR_VENDAEMAILASSUNTO" value={par.PAR_VENDAEMAILASSUNTO} set={setPar} onClick={() => abrirLoc('PAR_VENDAEMAILASSUNTO', 'ASSUNTOS')} onBlur={(e) => sairLoc('PAR_VENDAEMAILASSUNTO', 'ASSUNTOS', e)}/>
                            <PettFieldText size="col-lg-5 col-md-4 col-9" label="ASSUNTO DO E-MAIL DO PEDIDO" name="DESC_PAR_VENDAEMAILASSUNTO" value={par.DESC_PAR_VENDAEMAILASSUNTO ?? ''} readOnly disabled/>
                            <PettFieldLoc size="col-lg-1 col-md-2 col-3" label="ASSUNTO" name="PAR_VENDAZAPASSUNTO" value={par.PAR_VENDAZAPASSUNTO} set={setPar} onClick={() => abrirLoc('PAR_VENDAZAPASSUNTO', 'ASSUNTOS')} onBlur={(e) => sairLoc('PAR_VENDAZAPASSUNTO', 'ASSUNTOS', e)}/>
                            <PettFieldText size="col-lg-5 col-md-4 col-9" label="ASSUNTO DO WHATSAPP DO PEDIDO" name="DESC_PAR_VENDAZAPASSUNTO" value={par.DESC_PAR_VENDAZAPASSUNTO ?? ''} readOnly disabled/>
                        </div>
                        <h6 className="mt-3">Dias preferenciais</h6>
                        <div className="row g-1 mb-1">
                            <PettFieldDrop size="col-lg-1 col-md-2 col-3" label="DIA 01" name="PAR_DIAPREFERENCIAL01" value={par.PAR_DIAPREFERENCIAL01 ?? ''} set={setPar} options={selectSimNao}/>
                            <PettFieldDrop size="col-lg-1 col-md-2 col-3" label="DIA 02" name="PAR_DIAPREFERENCIAL02" value={par.PAR_DIAPREFERENCIAL02 ?? ''} set={setPar} options={selectSimNao}/>
                            <PettFieldDrop size="col-lg-1 col-md-2 col-3" label="DIA 03" name="PAR_DIAPREFERENCIAL03" value={par.PAR_DIAPREFERENCIAL03 ?? ''} set={setPar} options={selectSimNao}/>
                            <PettFieldDrop size="col-lg-1 col-md-2 col-3" label="DIA 04" name="PAR_DIAPREFERENCIAL04" value={par.PAR_DIAPREFERENCIAL04 ?? ''} set={setPar} options={selectSimNao}/>
                            <PettFieldDrop size="col-lg-1 col-md-2 col-3" label="DIA 05" name="PAR_DIAPREFERENCIAL05" value={par.PAR_DIAPREFERENCIAL05 ?? ''} set={setPar} options={selectSimNao}/>
                            <PettFieldDrop size="col-lg-1 col-md-2 col-3" label="DIA 06" name="PAR_DIAPREFERENCIAL06" value={par.PAR_DIAPREFERENCIAL06 ?? ''} set={setPar} options={selectSimNao}/>
                            <PettFieldDrop size="col-lg-1 col-md-2 col-3" label="DIA 07" name="PAR_DIAPREFERENCIAL07" value={par.PAR_DIAPREFERENCIAL07 ?? ''} set={setPar} options={selectSimNao}/>
                            <PettFieldDrop size="col-lg-1 col-md-2 col-3" label="DIA 08" name="PAR_DIAPREFERENCIAL08" value={par.PAR_DIAPREFERENCIAL08 ?? ''} set={setPar} options={selectSimNao}/>
                            <PettFieldDrop size="col-lg-1 col-md-2 col-3" label="DIA 09" name="PAR_DIAPREFERENCIAL09" value={par.PAR_DIAPREFERENCIAL09 ?? ''} set={setPar} options={selectSimNao}/>
                            <PettFieldDrop size="col-lg-1 col-md-2 col-3" label="DIA 10" name="PAR_DIAPREFERENCIAL10" value={par.PAR_DIAPREFERENCIAL10 ?? ''} set={setPar} options={selectSimNao}/>
                            <PettFieldDrop size="col-lg-1 col-md-2 col-3" label="DIA 11" name="PAR_DIAPREFERENCIAL11" value={par.PAR_DIAPREFERENCIAL11 ?? ''} set={setPar} options={selectSimNao}/>
                            <PettFieldDrop size="col-lg-1 col-md-2 col-3" label="DIA 12" name="PAR_DIAPREFERENCIAL12" value={par.PAR_DIAPREFERENCIAL12 ?? ''} set={setPar} options={selectSimNao}/>
                        </div>
                        <div className="row g-1 mb-1">
                            <PettFieldDrop size="col-lg-1 col-md-2 col-3" label="DIA 13" name="PAR_DIAPREFERENCIAL13" value={par.PAR_DIAPREFERENCIAL13 ?? ''} set={setPar} options={selectSimNao}/>
                            <PettFieldDrop size="col-lg-1 col-md-2 col-3" label="DIA 14" name="PAR_DIAPREFERENCIAL14" value={par.PAR_DIAPREFERENCIAL14 ?? ''} set={setPar} options={selectSimNao}/>
                            <PettFieldDrop size="col-lg-1 col-md-2 col-3" label="DIA 15" name="PAR_DIAPREFERENCIAL15" value={par.PAR_DIAPREFERENCIAL15 ?? ''} set={setPar} options={selectSimNao}/>
                            <PettFieldDrop size="col-lg-1 col-md-2 col-3" label="DIA 16" name="PAR_DIAPREFERENCIAL16" value={par.PAR_DIAPREFERENCIAL16 ?? ''} set={setPar} options={selectSimNao}/>
                            <PettFieldDrop size="col-lg-1 col-md-2 col-3" label="DIA 17" name="PAR_DIAPREFERENCIAL17" value={par.PAR_DIAPREFERENCIAL17 ?? ''} set={setPar} options={selectSimNao}/>
                            <PettFieldDrop size="col-lg-1 col-md-2 col-3" label="DIA 18" name="PAR_DIAPREFERENCIAL18" value={par.PAR_DIAPREFERENCIAL18 ?? ''} set={setPar} options={selectSimNao}/>
                            <PettFieldDrop size="col-lg-1 col-md-2 col-3" label="DIA 19" name="PAR_DIAPREFERENCIAL19" value={par.PAR_DIAPREFERENCIAL19 ?? ''} set={setPar} options={selectSimNao}/>
                            <PettFieldDrop size="col-lg-1 col-md-2 col-3" label="DIA 20" name="PAR_DIAPREFERENCIAL20" value={par.PAR_DIAPREFERENCIAL20 ?? ''} set={setPar} options={selectSimNao}/>
                            <PettFieldDrop size="col-lg-1 col-md-2 col-3" label="DIA 21" name="PAR_DIAPREFERENCIAL21" value={par.PAR_DIAPREFERENCIAL21 ?? ''} set={setPar} options={selectSimNao}/>
                            <PettFieldDrop size="col-lg-1 col-md-2 col-3" label="DIA 22" name="PAR_DIAPREFERENCIAL22" value={par.PAR_DIAPREFERENCIAL22 ?? ''} set={setPar} options={selectSimNao}/>
                            <PettFieldDrop size="col-lg-1 col-md-2 col-3" label="DIA 23" name="PAR_DIAPREFERENCIAL23" value={par.PAR_DIAPREFERENCIAL23 ?? ''} set={setPar} options={selectSimNao}/>
                            <PettFieldDrop size="col-lg-1 col-md-2 col-3" label="DIA 24" name="PAR_DIAPREFERENCIAL24" value={par.PAR_DIAPREFERENCIAL24 ?? ''} set={setPar} options={selectSimNao}/>
                        </div>
                        <div className="row g-1 mb-1">
                            <PettFieldDrop size="col-lg-1 col-md-2 col-3" label="DIA 25" name="PAR_DIAPREFERENCIAL25" value={par.PAR_DIAPREFERENCIAL25 ?? ''} set={setPar} options={selectSimNao}/>
                            <PettFieldDrop size="col-lg-1 col-md-2 col-3" label="DIA 26" name="PAR_DIAPREFERENCIAL26" value={par.PAR_DIAPREFERENCIAL26 ?? ''} set={setPar} options={selectSimNao}/>
                            <PettFieldDrop size="col-lg-1 col-md-2 col-3" label="DIA 27" name="PAR_DIAPREFERENCIAL27" value={par.PAR_DIAPREFERENCIAL27 ?? ''} set={setPar} options={selectSimNao}/>
                            <PettFieldDrop size="col-lg-1 col-md-2 col-3" label="DIA 28" name="PAR_DIAPREFERENCIAL28" value={par.PAR_DIAPREFERENCIAL28 ?? ''} set={setPar} options={selectSimNao}/>
                        </div>
                    </PettDrawerItem>
                </PettDrawer>
            </PettIf>
        </ColunaCentral>
        <Rodape/>

        {LocAberto && <LocAberto showModal={true} onCloseModal={(data) => { selecionar(data, setPar, mapa(loc.campo, loc.tipo)); setLoc(null); }}/>}
    </>
}

export default ParametrosFirenet;
