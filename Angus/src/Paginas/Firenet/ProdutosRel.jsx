//Atualizacoes:
//2026.12.08 - Criado a partir do ProdutosRel do Firenet: os 24 relatorios de produtos (ops rel01..rel24 de firenet/produtos). Os filtros
//             vao com o nome dos campos do form do Firenet (Edit1, ComboBox4, MaskEdit1...), que o Phill usa no mesmo codigo;
//             cada relatorio mostra so os filtros que o ComboBox2Change do Firenet habilitava.
//2026.12.08 - Todos os filtros ficam na tela; os que o relatorio nao usa ficam desabilitados. Almoxarifado nos relatorios de
//             estoque minimo/maximo e de quantidade (rel05..rel10), como no Firenet corrigido.
import { useEffect, useState } from 'react';

import { PettButton } from 'pett-componentes';
import { PettFieldDate } from 'pett-componentes';
import { PettFieldDrop } from 'pett-componentes';
import { PettFieldLoc } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettModal } from 'pett-componentes';

import { useLocalizar, ALMOXARIFADOS, FAMILIAS, FORNECEDORES, GRUPOS, MARCAS, PRODUTOS, UNIDADES } from '../../Hooks/useLocalizar';
import { useRelatorio } from '../../Hooks/useRelatorio';
import AlmoxarifadosLoc from '../../Componentes/Localizadores/AlmoxarifadosLoc';
import FamiliasLoc from '../../Componentes/Localizadores/FamiliasLoc';
import FornecedoresLoc from '../../Componentes/Localizadores/FornecedoresLoc';
import GruposLoc from '../../Componentes/Localizadores/GruposLoc';
import MarcasLoc from '../../Componentes/Localizadores/MarcasLoc';
import ProdutosLoc from '../../Componentes/Localizadores/ProdutosLoc';
import UnidadesLoc from '../../Componentes/Localizadores/UnidadesLoc';
import { formatarDataFb, formatarDataStr, primeiroDiaMes, ultimoDiaMes } from '../../Funcoes';

// filtros comuns do ComboBox2Change: datas, status, tipo, grupo, marca, unidade, fornecedor e familia.
const comuns = ['DATAS', 'ComboBox1', 'ComboBox4', 'Edit3', 'Edit7', 'Edit9', 'Edit11', 'Edit13'];
const estoque = [...comuns, 'ComboBox5', 'Edit15'];

// mesma ordem do ComboBox2 do ProdutosRel (rel01 = ItemIndex 0).
const relatorios = [
    { value: 'rel01', label: '01 - Ficha técnica', filtros: ['Edit1'] },
    { value: 'rel02', label: '02 - Tabela de preços', filtros: comuns },
    { value: 'rel03', label: '03 - Tabela de preços sem agrupamento', filtros: comuns },
    { value: 'rel04', label: '04 - Produtos', filtros: [...comuns, 'ComboBox3'] },
    { value: 'rel05', label: '05 - Produtos com quantidade abaixo do estoque mínimo', filtros: [...comuns, 'ComboBox3', 'Edit5'] },
    { value: 'rel06', label: '06 - Produtos com quantidade acima do estoque máximo', filtros: [...comuns, 'ComboBox3', 'Edit5'] },
    { value: 'rel07', label: '07 - Produtos com quantidade abaixo do estoque máximo', filtros: [...comuns, 'ComboBox3', 'Edit5'] },
    { value: 'rel08', label: '08 - Produtos com quantidade negativa', filtros: [...comuns, 'ComboBox3', 'Edit5'] },
    { value: 'rel09', label: '09 - Produtos com quantidade negativa ou zerada', filtros: [...comuns, 'ComboBox3', 'Edit5'] },
    { value: 'rel10', label: '10 - Produtos com quantidade diferente de zero', filtros: [...comuns, 'ComboBox3', 'Edit5'] },
    { value: 'rel11', label: '11 - Produtos com quantidade diferente do total dos almoxarifados', filtros: comuns },
    { value: 'rel12', label: '12 - Produtos com preço de custo zerado ou negativo', filtros: comuns },
    { value: 'rel13', label: '13 - Produtos com código de fornecedores', filtros: comuns },
    { value: 'rel14', label: '14 - Produtos compostos sintético', filtros: ['DATAS', 'ComboBox1', 'ComboBox4', 'Edit3', 'Edit13'] },
    { value: 'rel15', label: '15 - Produtos compostos analítico', filtros: ['DATAS', 'ComboBox1', 'ComboBox4', 'Edit1', 'Edit3', 'Edit13'] },
    { value: 'rel16', label: '16 - Produtos compostos com preço de custo menor que o da composição', filtros: comuns },
    { value: 'rel17', label: '17 - Produtos compostos de um produto', filtros: ['Edit1'] },
    { value: 'rel18', label: '18 - Produtos por grupo sem foto', filtros: comuns },
    { value: 'rel19', label: '19 - Produtos por unidade de medida', filtros: comuns },
    { value: 'rel20', label: '20 - Produtos vs produtos reais', filtros: comuns },
    { value: 'rel21', label: '21 - Posição atual do estoque', filtros: estoque },
    { value: 'rel22', label: '22 - Posição atual do estoque - sem valores', filtros: estoque },
    { value: 'rel23', label: '23 - Posição atual do estoque por almoxarifado', filtros: [...estoque, 'Edit5'] },
    { value: 'rel24', label: '24 - Posição atual do estoque por almoxarifado - sem valores', filtros: [...estoque, 'Edit5'] },
];

const opcoes = (lista) => lista.map((item) => ({ value: item, label: item }));

// combos do ProdutosRel: os textos sao os mesmos do Firenet (o Phill compara com eles).
const combos = [
    { campo: 'ComboBox1', label: 'STATUS',                    options: opcoes(['TODOS', 'ATIVOS', 'INATIVOS']) },
    { campo: 'ComboBox4', label: 'TIPO',                      options: opcoes(['TODOS', 'PRODUTO', 'SERVIÇO']) },
    { campo: 'ComboBox3', label: 'COMPOSTO',                  options: opcoes(['TODOS', 'SIM', 'NAO']) },
    { campo: 'ComboBox5', label: 'MOSTRAR QUANTIDADE ZERO',   options: [{ value: 'S', label: 'SIM' }, { value: 'N', label: 'NÃO' }] },
];

// filtros com localizador: codigo (campo), descricao (nome) e o mapa do registro do localizador.
const locs = [
    { campo: 'Edit1',  nome: 'Edit2',  label: 'PRODUTO',      labelNome: 'NOME PRODUTO',           loc: 'produto',     tabela: PRODUTOS,      mapa: { Edit1: 'PRO_CODIGO', Edit2: 'PRO_NOME' }, inteiro: true },
    { campo: 'Edit5',  nome: 'Edit6',  label: 'ALMOXARIFADO', labelNome: 'DESCRIÇÃO ALMOXARIFADO', loc: 'almoxarifado', tabela: ALMOXARIFADOS, mapa: { Edit5: 'ALM_CODIGO', Edit6: 'ALM_DESCRICAO' }, inteiro: true },
    { campo: 'Edit13', nome: 'Edit14', label: 'FAMÍLIA',      labelNome: 'DESCRIÇÃO FAMÍLIA',      loc: 'familia',     tabela: FAMILIAS,      mapa: { Edit13: 'FAM_CODIGO', Edit14: 'FAM_DESCRICAO' }, inteiro: true },
    { campo: 'Edit3',  nome: 'Edit4',  label: 'GRUPO',        labelNome: 'DESCRIÇÃO GRUPO',        loc: 'grupo',       tabela: GRUPOS,        mapa: { Edit3: 'GRU_CODIGO', Edit4: 'GRU_DESCRICAO' }, inteiro: true },
    { campo: 'Edit7',  nome: 'Edit8',  label: 'MARCA',        labelNome: 'DESCRIÇÃO MARCA',        loc: 'marca',       tabela: MARCAS,        mapa: { Edit7: 'MAR_CODIGO', Edit8: 'MAR_DESCRICAO' }, inteiro: true },
    { campo: 'Edit9',  nome: 'Edit10', label: 'UNIDADE',      labelNome: 'DESCRIÇÃO UNIDADE',      loc: 'unidade',     tabela: UNIDADES,      mapa: { Edit9: 'UNI_CODIGO', Edit10: 'UNI_DESCRICAO' }, inteiro: false },
    { campo: 'Edit11', nome: 'Edit12', label: 'FORNECEDOR',   labelNome: 'NOME FORNECEDOR',        loc: 'fornecedor',  tabela: FORNECEDORES,  mapa: { Edit11: 'FOR_CODIGO', Edit12: 'FOR_NOME' }, inteiro: true },
];

// valores iniciais do FormCreate do ProdutosRel (combos no primeiro item, datas no mes atual).
const inicial = () => {
    const valores = { CODIGO: 'rel01', DATAINICIAL: formatarDataFb(primeiroDiaMes()), DATAFINAL: formatarDataFb(ultimoDiaMes()) };
    for (let i = 1; i <= 15; i++) valores['Edit' + i] = '';
    combos.forEach((combo) => { valores[combo.campo] = combo.options[0].value; });
    return valores;
};

function ProdutosRel(props) {
    const { showModal, onCloseModal, produto } = props;
    const { localizar, selecionar } = useLocalizar();
    const { imprimir } = useRelatorio('firenet/produtos', 'ProdutosRel imprimir');
    const [ showLoc, setShowLoc ] = useState('');
    const [ filtros, setFiltros ] = useState(inicial);

    // aberto com um produto na tela: ja vem no filtro de produto (ficha tecnica, compostos).
    useEffect(() => {
        if (showModal && produto?.PRO_CODIGO) setFiltros((atual) => ({ ...atual, Edit1: String(produto.PRO_CODIGO), Edit2: produto.PRO_NOME ?? '' }));
    }, [showModal, produto?.PRO_CODIGO]);

    const usados = (relatorios.find((item) => item.value === filtros.CODIGO) || relatorios[0]).filtros;
    const usa = (campo) => usados.includes(campo);

    function gerar() {
        // filtro que o relatorio nao usa vai vazio (ou no padrao), como os campos desabilitados do Firenet.
        const padrao = inicial();
        const dados = { op: filtros.CODIGO };
        for (let i = 1; i <= 15; i++) dados['Edit' + i] = '';
        combos.forEach((combo) => { dados[combo.campo] = usa(combo.campo) ? filtros[combo.campo] : padrao[combo.campo]; });
        locs.forEach((item) => { if (usa(item.campo) && filtros[item.campo]) { dados[item.campo] = filtros[item.campo]; dados[item.nome] = filtros[item.nome]; } });
        if (usa('Edit15')) dados.Edit15 = filtros.Edit15;
        dados.MaskEdit1 = usa('DATAS') ? formatarDataStr(formatarDataFb(filtros.DATAINICIAL)) : '';
        dados.MaskEdit2 = usa('DATAS') ? formatarDataStr(formatarDataFb(filtros.DATAFINAL)) : '';
        imprimir(dados);
    }

    function fecharLoc(data, mapa) {
        selecionar(data, setFiltros, mapa);
        setShowLoc('');
    }

    const locAberto = (nome) => showLoc === nome;
    const mapaDe = (nome) => locs.find((item) => item.loc === nome).mapa;

    return <>
        <PettModal show={showModal} title="Relatórios de Produtos" fechar={false} size="lg" position="top">
            <div className="row g-1 mb-1">
                <PettFieldDrop size="col-12" label="TIPO DE RELATÓRIO" name="CODIGO" value={filtros.CODIGO} set={setFiltros} options={relatorios}/>
            </div>
            <div className="row g-1 mb-1">
                <PettFieldDate size="col-lg-3 col-6" label="CADASTRO INICIAL" name="DATAINICIAL" value={filtros.DATAINICIAL} set={setFiltros} disabled={!usa('DATAS')}/>
                <PettFieldDate size="col-lg-3 col-6" label="CADASTRO FINAL" name="DATAFINAL" value={filtros.DATAFINAL} set={setFiltros} disabled={!usa('DATAS')}/>
                {combos.map((combo) => (
                    <PettFieldDrop key={combo.campo} size="col-lg-3 col-6" label={combo.label} name={combo.campo} value={filtros[combo.campo]} set={setFiltros} options={combo.options} disabled={!usa(combo.campo)}/>
                ))}
                <PettFieldText size="col-lg-6 col-12" label="LOCALIZAÇÃO" name="Edit15" value={filtros.Edit15} set={setFiltros} readOnly={!usa('Edit15')} disabled={!usa('Edit15')}/>
            </div>

            {locs.map((item) => (
                <div className="row g-1 mb-1" key={item.campo}>
                    <PettFieldLoc size="col-3" label={item.label} name={item.campo} value={filtros[item.campo]} set={setFiltros} keyfilter={item.inteiro ? 'int' : undefined} onClick={() => setShowLoc(item.loc)} onBlur={(e) => localizar(item.tabela, e.target.value, setFiltros, item.mapa)} readOnly={!usa(item.campo)} disabled={!usa(item.campo)}/>
                    <PettFieldText size="col-9" label={item.labelNome} name={item.nome} value={filtros[item.nome]} readOnly disabled/>
                </div>
            ))}

            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-end gap-1">
                    <PettButton caption="Gerar" icone="checkmark" click={gerar}/>
                    <PettButton caption="Cancelar" icone="cancel" click={() => onCloseModal()}/>
                </div>
            </PettModal.Footer>
        </PettModal>

        <ProdutosLoc      showModal={locAberto('produto')}      onCloseModal={(data) => fecharLoc(data, mapaDe('produto'))}/>
        <AlmoxarifadosLoc showModal={locAberto('almoxarifado')} onCloseModal={(data) => fecharLoc(data, mapaDe('almoxarifado'))}/>
        <FamiliasLoc      showModal={locAberto('familia')}      onCloseModal={(data) => fecharLoc(data, mapaDe('familia'))}/>
        <GruposLoc        showModal={locAberto('grupo')}        onCloseModal={(data) => fecharLoc(data, mapaDe('grupo'))}/>
        <MarcasLoc        showModal={locAberto('marca')}        onCloseModal={(data) => fecharLoc(data, mapaDe('marca'))}/>
        <UnidadesLoc      showModal={locAberto('unidade')}      onCloseModal={(data) => fecharLoc(data, mapaDe('unidade'))}/>
        <FornecedoresLoc  showModal={locAberto('fornecedor')}   onCloseModal={(data) => fecharLoc(data, mapaDe('fornecedor'))}/>
    </>
}

export default ProdutosRel;
