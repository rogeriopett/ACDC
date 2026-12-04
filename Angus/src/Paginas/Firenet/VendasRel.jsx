//Atualizacoes:
//2026.12.02 - Criado a partir do VendasRel do Firenet: os 31 relatorios de vendas (ops rel01..rel31 de firenet/vendas). Os filtros
//             vao com o nome dos campos do form do Firenet (Edit1, ComboBox4, MaskEdit1...), que o Phill usa no mesmo codigo;
//             cada relatorio mostra so os filtros que o ComboBox1Change do Firenet habilitava.
//2026.12.04 - Vendas por familia, grupo e marca (rel21..rel23): filtros Entrada/Saida (ComboBox8) e Devolucao (ComboBox9), como no Firenet.
import { useState } from 'react';

import { PettButton } from 'pett-componentes';
import { PettFieldDate } from 'pett-componentes';
import { PettFieldDrop } from 'pett-componentes';
import { PettFieldLoc } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettIf } from 'pett-componentes';
import { PettModal } from 'pett-componentes';

import { useLocalizar, ATIVIDADES, CIDADES, CLIENTES, CONDICOES, FAMILIAS, FORNECEDORES, GRUPOS, LOCAIS, MARCAS, PRODUTOS, VENDEDORES } from '../../Hooks/useLocalizar';
import { useRelatorio } from '../../Hooks/useRelatorio';
import AtividadesLoc from '../../Componentes/Localizadores/AtividadesLoc';
import CidadesLoc from '../../Componentes/Localizadores/CidadesLoc';
import ClassFiscalLoc from '../../Componentes/Localizadores/ClassFiscalLoc';
import ClientesLoc from '../../Componentes/Localizadores/ClientesLoc';
import CondicoesLoc from '../../Componentes/Localizadores/CondicoesLoc';
import FamiliasLoc from '../../Componentes/Localizadores/FamiliasLoc';
import FornecedoresLoc from '../../Componentes/Localizadores/FornecedoresLoc';
import GruposLoc from '../../Componentes/Localizadores/GruposLoc';
import LocaisLoc from '../../Componentes/Localizadores/LocaisLoc';
import MarcasLoc from '../../Componentes/Localizadores/MarcasLoc';
import ProdutosLoc from '../../Componentes/Localizadores/ProdutosLoc';
import VendedoresLoc from '../../Componentes/Localizadores/VendedoresLoc';
import { selectEstados } from '../../Combox';
import { formatarDataFb, formatarDataStr, primeiroDiaMes, ultimoDiaMes } from '../../Funcoes';

// mesma ordem do ComboBox1 do VendasRel (rel01 = ItemIndex 0). filtros: campos habilitados no ComboBox1Change.
const relatorios = [
    { value: 'rel01', label: '01 - Análise valor de venda vs tabela de preço', filtros: ['ComboBox3', 'ComboBox4', 'Edit1', 'Edit3', 'Edit5', 'Edit8'] },
    { value: 'rel02', label: '02 - Comissões por vendedor analítico', filtros: ['ComboBox4', 'Edit1'] },
    { value: 'rel03', label: '03 - Comissões por vendedor sintético', filtros: ['ComboBox4', 'Edit1'] },
    { value: 'rel04', label: '04 - Curva ABC clientes', filtros: ['ComboBox4', 'ComboBox8', 'ComboBox9', 'Edit1'] },
    { value: 'rel05', label: '05 - Curva ABC produtos', filtros: ['ComboBox4', 'ComboBox8', 'ComboBox9', 'Edit5', 'Edit15'] },
    { value: 'rel06', label: '06 - Frequencia de vendas mensal por vendedor', filtros: ['ComboBox4', 'Edit1', 'Edit3', 'Edit21', 'Edit23'] },
    { value: 'rel07', label: '07 - Frequencia de vendas por vendedor', filtros: ['ComboBox4', 'Edit1', 'Edit3', 'Edit7'] },
    { value: 'rel08', label: '08 - Frequencia de vendas sem agrupamento', filtros: ['ComboBox4', 'Edit1', 'Edit3', 'Edit7'] },
    { value: 'rel09', label: '09 - Margem bruta', filtros: ['ComboBox4', 'Edit1', 'Edit8'] },
    { value: 'rel10', label: '10 - Melhores clientes por item vendido', filtros: ['ComboBox4', 'Edit5', 'Edit7', 'Edit8'] },
    { value: 'rel11', label: '11 - Produtos vendidos por cliente', filtros: ['ComboBox4', 'ComboBox5', 'Edit1', 'Edit3', 'Edit8'] },
    { value: 'rel12', label: '12 - Produtos vendidos por vendedor', filtros: ['ComboBox4', 'ComboBox5', 'Edit1', 'Edit3', 'Edit8'] },
    { value: 'rel13', label: '13 - Protocolo de entrega a transportadora', filtros: ['ComboBox4', 'ComboBox5', 'Edit25'] },
    { value: 'rel14', label: '14 - Rastreamento de lotes', filtros: ['ComboBox4', 'Edit1', 'Edit3', 'Edit10'] },
    { value: 'rel15', label: '15 - Trocas por vendedor', filtros: ['ComboBox4', 'ComboBox5', 'Edit1', 'Edit3'] },
    { value: 'rel16', label: '16 - Vendas por classificação fiscal', filtros: ['ComboBox4', 'Edit1', 'Edit8', 'Edit28'] },
    { value: 'rel17', label: '17 - Vendas por cliente', filtros: ['ComboBox4', 'ComboBox6', 'ComboBox7', 'Edit1', 'Edit3'] },
    { value: 'rel18', label: '18 - Vendas por cliente com itens', filtros: ['ComboBox4', 'ComboBox6', 'ComboBox7', 'Edit3'] },
    { value: 'rel19', label: '19 - Vendas por condição de pagamento analítico', filtros: ['ComboBox4', 'ComboBox6', 'ComboBox7', 'Edit1', 'Edit13'] },
    { value: 'rel20', label: '20 - Vendas por condição de pagamento sintético', filtros: ['ComboBox4', 'ComboBox6', 'ComboBox7', 'Edit1', 'Edit13'] },
    { value: 'rel21', label: '21 - Vendas por família', filtros: ['ComboBox4', 'ComboBox6', 'ComboBox7', 'ComboBox8', 'ComboBox9', 'Edit1', 'Edit3', 'Edit8', 'Edit15'] },
    { value: 'rel22', label: '22 - Vendas por grupo', filtros: ['ComboBox4', 'ComboBox6', 'ComboBox7', 'ComboBox8', 'ComboBox9', 'Edit1', 'Edit3', 'Edit5', 'Edit8', 'Edit19'] },
    { value: 'rel23', label: '23 - Vendas por marca', filtros: ['ComboBox4', 'ComboBox6', 'ComboBox7', 'ComboBox8', 'ComboBox9', 'Edit1', 'Edit3', 'Edit8', 'Edit11'] },
    { value: 'rel24', label: '24 - Vendas por produto', filtros: ['ComboBox4', 'Edit1', 'Edit8'] },
    { value: 'rel25', label: '25 - Vendas por ramo de atividade', filtros: ['ComboBox4', 'ComboBox5', 'ComboBox6', 'ComboBox7', 'Edit1', 'Edit3', 'Edit21', 'Edit23'] },
    { value: 'rel26', label: '26 - Vendas por vendedor analítico', filtros: ['ComboBox4', 'ComboBox5', 'ComboBox6', 'ComboBox7', 'ComboBox8', 'ComboBox9', 'Edit1', 'Edit3', 'Edit23'] },
    { value: 'rel27', label: '27 - Vendas por vendedor e cidade', filtros: ['ComboBox4', 'Edit1', 'Edit3', 'Edit17'] },
    { value: 'rel28', label: '28 - Vendas por vendedor e estado', filtros: ['ComboBox4', 'Edit1', 'Edit3', 'Edit19'] },
    { value: 'rel29', label: '29 - Vendas por vendedor e tipo de frete', filtros: ['ComboBox2', 'ComboBox4', 'Edit1', 'Edit3'] },
    { value: 'rel30', label: '30 - Vendas por vendedor sintético', filtros: ['ComboBox4', 'ComboBox5', 'ComboBox6', 'ComboBox7', 'ComboBox8', 'ComboBox9', 'Edit1'] },
    { value: 'rel31', label: '31 - Vendas por cliente com itens e data de entrega', filtros: ['ComboBox4', 'ComboBox5', 'ComboBox6', 'ComboBox7', 'Edit3'] },
];

const opcoes = (lista) => lista.map((item) => ({ value: item, label: item }));

// combos do VendasRel: os textos sao os mesmos do Firenet (o SQL compara com eles).
const combos = [
    { campo: 'ComboBox4', label: 'STATUS',          options: opcoes(['TODAS', 'ABERTAS', 'CANCELADAS', 'FINALIZADAS', 'INUTILIZADAS']) },
    { campo: 'ComboBox5', label: 'DATA',            options: opcoes(['EMISSAO PEDIDO', 'EMISSAO NOTA', 'DATA ENTREGA']) },
    { campo: 'ComboBox8', label: 'ENTRADA/SAÍDA',   options: opcoes(['TODOS', 'ENTRADA', 'SAIDA']) },
    { campo: 'ComboBox6', label: 'VIA INTERNET',    options: opcoes(['TODOS', 'SIM - ABERTOS', 'SIM - FINALIZADOS', 'NAO']) },
    { campo: 'ComboBox7', label: 'ENTREGUE',        options: opcoes(['TODOS', 'SIM', 'NAO']) },
    { campo: 'ComboBox9', label: 'DEVOLUÇÃO',       options: opcoes(['TODOS', 'SIM', 'NAO']) },
    { campo: 'ComboBox3', label: 'TABELA DE PREÇO', options: opcoes(['NENHUMA', 'PRECO VENDA', 'TABELA 1', 'TABELA 2', 'TABELA 3', 'TABELA 4', 'TABELA 5', 'TABELA 6']) },
    { campo: 'ComboBox2', label: 'FRETE',           options: opcoes(['0 - EMITENTE', '1 - DEST/REM', '2 - TERCEIROS', '9 - SEM FRETE']) },
];

// filtros com localizador: codigo (campo), descricao (nome) e o mapa do registro do localizador.
const locs = [
    { campo: 'Edit1',  nome: 'Edit2',  label: 'VENDEDOR',          labelNome: 'NOME VENDEDOR',      loc: 'vendedor',    tabela: VENDEDORES,   mapa: { Edit1: 'VEN_CODIGO', Edit2: 'VEN_NOME' } },
    { campo: 'Edit3',  nome: 'Edit4',  label: 'CLIENTE',           labelNome: 'NOME CLIENTE',       loc: 'cliente',     tabela: CLIENTES,     mapa: { Edit3: 'CLI_CODIGO', Edit4: 'CLI_NOME' } },
    { campo: 'Edit25', nome: 'Edit26', label: 'TRANSPORTADORA',    labelNome: 'NOME TRANSPORTADORA', loc: 'fornecedor', tabela: FORNECEDORES, mapa: { Edit25: 'FOR_CODIGO', Edit26: 'FOR_NOME' } },
    { campo: 'Edit8',  nome: 'Edit9',  label: 'PRODUTO',           labelNome: 'NOME PRODUTO',       loc: 'produto',     tabela: PRODUTOS,     mapa: { Edit8: 'PRO_CODIGO', Edit9: 'PRO_NOME' } },
    { campo: 'Edit15', nome: 'Edit16', label: 'FAMÍLIA',           labelNome: 'DESCRIÇÃO FAMÍLIA',  loc: 'familia',     tabela: FAMILIAS,     mapa: { Edit15: 'FAM_CODIGO', Edit16: 'FAM_DESCRICAO' } },
    { campo: 'Edit5',  nome: 'Edit6',  label: 'GRUPO',             labelNome: 'DESCRIÇÃO GRUPO',    loc: 'grupo',       tabela: GRUPOS,       mapa: { Edit5: 'GRU_CODIGO', Edit6: 'GRU_DESCRICAO' } },
    { campo: 'Edit11', nome: 'Edit12', label: 'MARCA',             labelNome: 'DESCRIÇÃO MARCA',    loc: 'marca',       tabela: MARCAS,       mapa: { Edit11: 'MAR_CODIGO', Edit12: 'MAR_DESCRICAO' } },
    { campo: 'Edit13', nome: 'Edit14', label: 'CONDIÇÃO PAGTO',    labelNome: 'DESCRIÇÃO CONDIÇÃO', loc: 'condicao',    tabela: CONDICOES,    mapa: { Edit13: 'CPG_CODIGO', Edit14: 'CPG_DESCRICAO' } },
    { campo: 'Edit17', nome: 'Edit18', label: 'CIDADE',            labelNome: 'NOME CIDADE',        loc: 'cidade',      tabela: CIDADES,      mapa: { Edit17: 'CID_CODIGO', Edit18: 'CID_NOME' } },
    { campo: 'Edit21', nome: 'Edit22', label: 'RAMO DE ATIVIDADE', labelNome: 'DESCRIÇÃO RAMO',     loc: 'atividade',   tabela: ATIVIDADES,   mapa: { Edit21: 'ATI_CODIGO', Edit22: 'ATI_DESCRICAO' } },
    { campo: 'Edit23', nome: 'Edit24', label: 'LOCAL TRABALHO',    labelNome: 'DESCRIÇÃO LOCAL',    loc: 'local',       tabela: LOCAIS,       mapa: { Edit23: 'LCA_CODIGO', Edit24: 'LCA_DESCRICAO' } },
];
const mapaClassFiscal = { Edit28: 'CLF_CODIGO', Edit29: 'CLF_EXCECAO', Edit30: 'CLF_DESCRICAO' };

// valores iniciais do FormCreate do VendasRel (combos no primeiro item, Edit7 = 20).
const inicial = () => {
    const valores = { CODIGO: 'rel01', DATAINICIAL: formatarDataFb(primeiroDiaMes()), DATAFINAL: formatarDataFb(ultimoDiaMes()), Edit7: '20', Edit10: '' };
    for (let i = 1; i <= 32; i++) if (valores['Edit' + i] === undefined) valores['Edit' + i] = '';
    combos.forEach((combo) => { valores[combo.campo] = combo.options[0].value; });
    return valores;
};

function VendasRel(props) {
    const { showModal, onCloseModal } = props;
    const { localizar, selecionar } = useLocalizar();
    const { imprimir } = useRelatorio('firenet/vendas', 'VendasRel imprimir');
    const [ showLoc, setShowLoc ] = useState('');
    const [ filtros, setFiltros ] = useState(inicial);

    const usados = (relatorios.find((item) => item.value === filtros.CODIGO) || relatorios[0]).filtros;
    const usa = (campo) => usados.includes(campo);

    function gerar() {
        // filtro que o relatorio nao usa vai vazio (ou no padrao), como os campos desabilitados do Firenet.
        const padrao = inicial();
        const dados = { op: filtros.CODIGO };
        for (let i = 1; i <= 32; i++) dados['Edit' + i] = '';
        combos.forEach((combo) => { dados[combo.campo] = usa(combo.campo) ? filtros[combo.campo] : padrao[combo.campo]; });
        dados.ComboBox3_IDX = String(Math.max(0, combos.find((c) => c.campo === 'ComboBox3').options.findIndex((o) => o.value === dados.ComboBox3)));
        locs.forEach((item) => { if (usa(item.campo)) { dados[item.campo] = filtros[item.campo]; dados[item.nome] = filtros[item.nome]; } });
        dados.Edit7 = usa('Edit7') ? (filtros.Edit7 || '20') : '20';
        if (usa('Edit10')) { dados.Edit10 = filtros.Edit10; dados.Edit27 = filtros.Edit10; }
        if (usa('Edit19') && filtros.Edit19) {
            dados.Edit19 = filtros.Edit19;
            dados.Edit20 = selectEstados.find((item) => item.value === filtros.Edit19)?.label ?? filtros.Edit19;
        }
        if (usa('Edit28')) { dados.Edit28 = filtros.Edit28; dados.Edit29 = filtros.Edit29; dados.Edit30 = filtros.Edit30; }
        dados.MaskEdit1 = formatarDataStr(formatarDataFb(filtros.DATAINICIAL));
        dados.MaskEdit2 = formatarDataStr(formatarDataFb(filtros.DATAFINAL));
        imprimir(dados);
    }

    function fecharLoc(data, mapa) {
        selecionar(data, setFiltros, mapa);
        setShowLoc('');
    }

    const locAberto = (nome) => showLoc === nome;
    const mapaDe = (nome) => locs.find((item) => item.loc === nome).mapa;

    return <>
        <PettModal show={showModal} title="Relatórios de Vendas" fechar={false} size="lg" position="top">
            <div className="row g-1 mb-1">
                <PettFieldDrop size="col-12" label="TIPO DE RELATÓRIO" name="CODIGO" value={filtros.CODIGO} set={setFiltros} options={relatorios}/>
            </div>
            <div className="row g-1 mb-1">
                <PettFieldDate size="col-lg-3 col-6" label="DATA INICIAL" name="DATAINICIAL" value={filtros.DATAINICIAL} set={setFiltros}/>
                <PettFieldDate size="col-lg-3 col-6" label="DATA FINAL" name="DATAFINAL" value={filtros.DATAFINAL} set={setFiltros}/>
                {combos.filter((combo) => usa(combo.campo)).map((combo) => (
                    <PettFieldDrop key={combo.campo} size="col-lg-3 col-6" label={combo.label} name={combo.campo} value={filtros[combo.campo]} set={setFiltros} options={combo.options}/>
                ))}
                <PettIf condicional={usa('Edit7')}>
                    <PettFieldText size="col-lg-3 col-6" label="QTDE" name="Edit7" value={filtros.Edit7} set={setFiltros} keyfilter="int"/>
                </PettIf>
            </div>

            {locs.filter((item) => usa(item.campo)).map((item) => (
                <div className="row g-1 mb-1" key={item.campo}>
                    <PettFieldLoc size="col-3" label={item.label} name={item.campo} value={filtros[item.campo]} set={setFiltros} keyfilter="int" onClick={() => setShowLoc(item.loc)} onBlur={(e) => localizar(item.tabela, e.target.value, setFiltros, item.mapa)}/>
                    <PettFieldText size="col-9" label={item.labelNome} name={item.nome} value={filtros[item.nome]} readOnly disabled/>
                </div>
            ))}

            <PettIf condicional={usa('Edit19')}>
                <div className="row g-1 mb-1">
                    <PettFieldDrop size="col-12" label="ESTADO" name="Edit19" value={filtros.Edit19} set={setFiltros} options={[{ value: '', label: 'TODOS' }, ...selectEstados]}/>
                </div>
            </PettIf>
            <PettIf condicional={usa('Edit10')}>
                <div className="row g-1 mb-1">
                    <PettFieldText size="col-6" label="LOTE PRODUTO" name="Edit10" value={filtros.Edit10} set={setFiltros}/>
                </div>
            </PettIf>
            <PettIf condicional={usa('Edit28')}>
                <div className="row g-1 mb-1">
                    <PettFieldLoc size="col-3" label="CLASSIF. FISCAL" name="Edit28" value={filtros.Edit28} set={setFiltros} onClick={() => setShowLoc('classfiscal')} readOnly/>
                    <PettFieldText size="col-2" label="EXCEÇÃO" name="Edit29" value={filtros.Edit29} readOnly disabled/>
                    <PettFieldText size="col-7" label="DESCRIÇÃO (USE A LUPA)" name="Edit30" value={filtros.Edit30} readOnly disabled/>
                </div>
            </PettIf>

            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-end gap-1">
                    <PettButton caption="Gerar" icone="checkmark" click={gerar}/>
                    <PettButton caption="Cancelar" icone="cancel" click={() => onCloseModal()}/>
                </div>
            </PettModal.Footer>
        </PettModal>

        <VendedoresLoc   showModal={locAberto('vendedor')}    onCloseModal={(data) => fecharLoc(data, mapaDe('vendedor'))}/>
        <ClientesLoc     showModal={locAberto('cliente')}     onCloseModal={(data) => fecharLoc(data, mapaDe('cliente'))}/>
        <FornecedoresLoc showModal={locAberto('fornecedor')}  onCloseModal={(data) => fecharLoc(data, mapaDe('fornecedor'))}/>
        <ProdutosLoc     showModal={locAberto('produto')}     onCloseModal={(data) => fecharLoc(data, mapaDe('produto'))}/>
        <FamiliasLoc     showModal={locAberto('familia')}     onCloseModal={(data) => fecharLoc(data, mapaDe('familia'))}/>
        <GruposLoc       showModal={locAberto('grupo')}       onCloseModal={(data) => fecharLoc(data, mapaDe('grupo'))}/>
        <MarcasLoc       showModal={locAberto('marca')}       onCloseModal={(data) => fecharLoc(data, mapaDe('marca'))}/>
        <CondicoesLoc    showModal={locAberto('condicao')}    onCloseModal={(data) => fecharLoc(data, mapaDe('condicao'))}/>
        <CidadesLoc      showModal={locAberto('cidade')}      onCloseModal={(data) => fecharLoc(data, mapaDe('cidade'))}/>
        <AtividadesLoc   showModal={locAberto('atividade')}   onCloseModal={(data) => fecharLoc(data, mapaDe('atividade'))}/>
        <LocaisLoc       showModal={locAberto('local')}       onCloseModal={(data) => fecharLoc(data, mapaDe('local'))}/>
        <ClassFiscalLoc  showModal={locAberto('classfiscal')} onCloseModal={(data) => fecharLoc(data, mapaClassFiscal)}/>
    </>
}

export default VendasRel;
