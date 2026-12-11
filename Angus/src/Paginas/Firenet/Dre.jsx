//Atualizacoes:
//2026.12.07 - Criado: DRE gerencial (FormDre do Firenet, rota firenet/dre): filtros das vendas e das despesas, percentuais sobre a
//             receita, o demonstrativo calculado (op calcular) e a impressao (op relatorio, DreFast).
import { useContext, useState } from 'react';

import { PettButton } from 'pett-componentes';
import { PettColumn } from 'pett-componentes';
import { PettFieldCheck } from 'pett-componentes';
import { PettFieldDate } from 'pett-componentes';
import { PettFieldDrop } from 'pett-componentes';
import { PettFieldLoc } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettGrid } from 'pett-componentes';
import { PettIf } from 'pett-componentes';
import { PettMensagem } from 'pett-componentes';

import Api from '../../Api';
import { AuthContext } from '../../Contextos/Auth';
import { useLocalizar, AGRUPADORES, DESPESAS, FAMILIAS, FORNECEDORES, GRUPOS, MARCAS, PRODUTOS } from '../../Hooks/useLocalizar';
import { useRelatorio } from '../../Hooks/useRelatorio';
import BarraOpcoes from '../../Componentes/BarraOpcoes';
import BarraSuperior from '../../Componentes/BarraSuperior';
import ColunaCentral from '../../Componentes/ColunaCentral';
import Rodape from '../../Componentes/Rodape';
import AgrupadoresLoc from '../../Componentes/Localizadores/AgrupadoresLoc';
import DespesasLoc from '../../Componentes/Localizadores/DespesasLoc';
import FamiliasLoc from '../../Componentes/Localizadores/FamiliasLoc';
import FornecedoresLoc from '../../Componentes/Localizadores/FornecedoresLoc';
import GruposLoc from '../../Componentes/Localizadores/GruposLoc';
import MarcasLoc from '../../Componentes/Localizadores/MarcasLoc';
import ProdutosLoc from '../../Componentes/Localizadores/ProdutosLoc';
import { formatarDataFb, primeiroDiaMes, tratarCatch, ultimoDiaMes } from '../../Funcoes';

// ComboBox1 do FormDre: por qual data as despesas do contas a pagar entram (0 = nao considerar).
const selectDespesasPor = [
    { value: '0', label: 'NÃO CONSIDERAR' },
    { value: '1', label: 'DATA DE PAGAMENTO' },
    { value: '2', label: 'DATA DE VENCIMENTO' },
    { value: '3', label: 'DATA DE EMISSÃO' },
];

const mapaProdutos     = { PRODUTO: 'PRO_CODIGO', PRO_NOME: 'PRO_NOME' };
const mapaGrupos       = { GRUPO: 'GRU_CODIGO', GRU_DESCRICAO: 'GRU_DESCRICAO' };
const mapaFamilias     = { FAMILIA: 'FAM_CODIGO', FAM_DESCRICAO: 'FAM_DESCRICAO' };
const mapaMarcas       = { MARCA: 'MAR_CODIGO', MAR_DESCRICAO: 'MAR_DESCRICAO' };
const mapaFornecedores = { FORNECEDOR: 'FOR_CODIGO', FOR_NOME: 'FOR_NOME' };
const mapaDespesas     = { DESPESA: 'DES_CODIGO', DES_DESCRICAO: 'DES_DESCRICAO' };
const mapaAgrupadores  = { AGRUPADOR: 'AGR_CODIGO', AGR_DESCRICAO: 'AGR_DESCRICAO' };

const filtrosIniciais = () => ({
    DATAINICIAL: formatarDataFb(primeiroDiaMes()),
    DATAFINAL: formatarDataFb(ultimoDiaMes()),
    PRODUTO: '', PRO_NOME: '', GRUPO: '', GRU_DESCRICAO: '', FAMILIA: '', FAM_DESCRICAO: '', MARCA: '', MAR_DESCRICAO: '',
    FORNECEDOR: '', FOR_NOME: '',
    DESPESASPOR: '1', DESPESA: '', DES_DESCRICAO: '', AGRUPADOR: '', AGR_DESCRICAO: '', SEMCOMPRAS: false, FINANCEIRO: false,
    ICMS: '', PIS: '', COFINS: '', CUSTOFIXO: '', IRPJ: '', CSLL: '',
});

const formatarValor = (valor) => (valor === null || valor === undefined || valor === '') ? ''
    : Number(valor).toLocaleString('pt-BR', { minimumFractionDigits: 2, maximumFractionDigits: 2 });

function Dre() {
    const { logout, empresaSelecionada } = useContext(AuthContext);
    const { localizar, selecionar } = useLocalizar();
    const { imprimir } = useRelatorio('firenet/dre', 'Dre imprimir');
    const [ filtros, setFiltros ] = useState(filtrosIniciais);
    const [ linhas, setLinhas ] = useState([]);
    const [ calculado, setCalculado ] = useState(null);   // filtros do ultimo calculo (a impressao usa os mesmos)
    const [ loc, setLoc ] = useState('');                 // localizador aberto

    const semDespesas = filtros.DESPESASPOR === '0';

    // os campos que o Phill recebe (os percentuais vazios ficam vazios: ICMS, PIS e COFINS em branco usam os valores das vendas).
    function campos() {
        const f = filtros;
        return {
            DATAINICIAL: formatarDataFb(f.DATAINICIAL), DATAFINAL: formatarDataFb(f.DATAFINAL),
            PRODUTO: f.PRODUTO, GRUPO: f.GRUPO, FAMILIA: f.FAMILIA, MARCA: f.MARCA, FORNECEDOR: f.FORNECEDOR,
            DESPESASPOR: f.DESPESASPOR, DESPESA: semDespesas ? '' : f.DESPESA, AGRUPADOR: semDespesas ? '' : f.AGRUPADOR,
            SEMCOMPRAS: !semDespesas && f.SEMCOMPRAS ? 'S' : 'N', FINANCEIRO: f.FINANCEIRO ? 'S' : 'N',
            ICMS: f.ICMS, PIS: f.PIS, COFINS: f.COFINS, CUSTOFIXO: f.CUSTOFIXO, IRPJ: f.IRPJ, CSLL: f.CSLL,
        };
    }

    async function calcular() {
        if (!filtros.DATAINICIAL || !filtros.DATAFINAL) { PettMensagem.aviso('Ooops!', 'Informe o período.'); return; }
        if (formatarDataFb(filtros.DATAINICIAL) > formatarDataFb(filtros.DATAFINAL)) { PettMensagem.aviso('Ooops!', 'A data inicial não pode ser maior que a data final.'); return; }
        const dados = campos();
        const formData = new FormData();
        formData.set('op', 'calcular');
        formData.set('empresa', empresaSelecionada.value);
        Object.entries(dados).forEach(([campo, valor]) => formData.set(campo, valor ?? ''));
        PettMensagem.carregando('Processando...', 'Calculando o DRE...');
        try {
            const response = await Api.post('firenet/dre', formData);
            if (response.data.erro === 'S') throw response;
            PettMensagem.fechar();
            setLinhas((response.data.msg.LINHAS ?? []).map((l, i) => ({ ...l, ID: i })));
            setCalculado(dados);
        } catch (error) {
            PettMensagem.fechar();
            tratarCatch('Dre calcular', error, logout);
        }
    }

    function imprimirDre() {
        if (!calculado) { PettMensagem.aviso('Ooops!', 'Calcule o DRE antes de imprimir.'); return; }
        imprimir({ op: 'relatorio', ...calculado });
    }

    // estilo da linha pelo TIPO: T total (negrito, fundo), G agrupador (negrito), M margem (italico), D detalhe.
    const estilo = (row) => ({
        whiteSpace: 'pre',
        fontWeight: row.TIPO === 'T' || row.TIPO === 'G' ? 'bold' : undefined,
        fontStyle: row.TIPO === 'M' ? 'italic' : undefined,
    });
    const bodyDescricao = (row) => <span style={estilo(row)}>{row.DESCRICAO}</span>;
    const bodyValor = (row) => <span style={estilo(row)} className={row.TIPO === 'T' && Number(row.VALOR) < 0 ? 'text-danger' : undefined}>{row.TIPO === 'M' ? '' : formatarValor(row.VALOR)}</span>;
    const bodyPercentual = (row) => <span style={estilo(row)}>{formatarValor(row.PERCENTUAL)}</span>;

    // campo de codigo com localizador e a descricao ao lado.
    const campoLoc = (rotulo, nome, descricao, tabela, mapa, abrir, disabled = false) => <>
        <PettFieldLoc size="col-lg-2 col-md-3 col-4" label={rotulo} name={nome} value={filtros[nome]} set={setFiltros} keyfilter="int"
            onClick={() => setLoc(abrir)} onBlur={(e) => localizar(tabela, e.target.value, setFiltros, mapa)} readOnly={disabled} disabled={disabled}/>
        <PettFieldText size="col-lg-4 col-md-9 col-8" label="DESCRIÇÃO" name={descricao} value={filtros[descricao]} readOnly disabled/>
    </>;

    const percentual = (rotulo, nome) =>
        <PettFieldText size="col-lg-2 col-md-4 col-6" label={rotulo} name={nome} value={filtros[nome]} set={setFiltros} keyfilter="num"/>;

    return <>
        <BarraSuperior />
        <BarraOpcoes titulo="DRE - Demonstrativo do Resultado do Exercício" linkBack="/">
            <PettButton caption="Calcular" icone="calculator" click={calcular}/>
            <PettButton caption="Imprimir" icone="print" click={imprimirDre} disabled={!calculado}/>
            <PettButton caption="Limpar" icone="reset" click={() => { setFiltros(filtrosIniciais()); setLinhas([]); setCalculado(null); }}/>
        </BarraOpcoes>

        <ColunaCentral left="false" right="false" className="container-fluid pt-3">
            <div className="fw-bold mb-1">Vendas</div>
            <div className="row g-1 mb-1">
                <PettFieldDate size="col-lg-2 col-md-3 col-6" label="DATA INICIAL" name="DATAINICIAL" value={filtros.DATAINICIAL} set={setFiltros}/>
                <PettFieldDate size="col-lg-2 col-md-3 col-6" label="DATA FINAL" name="DATAFINAL" value={filtros.DATAFINAL} set={setFiltros}/>
            </div>
            <div className="row g-1 mb-1">
                {campoLoc('PRODUTO', 'PRODUTO', 'PRO_NOME', PRODUTOS, mapaProdutos, 'produtos')}
                {campoLoc('GRUPO', 'GRUPO', 'GRU_DESCRICAO', GRUPOS, mapaGrupos, 'grupos')}
            </div>
            <div className="row g-1 mb-1">
                {campoLoc('FAMÍLIA', 'FAMILIA', 'FAM_DESCRICAO', FAMILIAS, mapaFamilias, 'familias')}
                {campoLoc('MARCA', 'MARCA', 'MAR_DESCRICAO', MARCAS, mapaMarcas, 'marcas')}
            </div>
            <div className="row g-1 mb-1">
                {campoLoc('FORNECEDOR', 'FORNECEDOR', 'FOR_NOME', FORNECEDORES, mapaFornecedores, 'fornecedores')}
            </div>

            <div className="fw-bold mt-3 mb-1">Despesas (contas a pagar)</div>
            <div className="row g-1 mb-1">
                <PettFieldDrop size="col-lg-3 col-md-4 col-12" label="CONSIDERAR POR" name="DESPESASPOR" value={filtros.DESPESASPOR} set={setFiltros} options={selectDespesasPor}/>
            </div>
            <div className="row g-1 mb-1">
                {campoLoc('DESPESA', 'DESPESA', 'DES_DESCRICAO', DESPESAS, mapaDespesas, 'despesas', semDespesas)}
                {campoLoc('AGRUPADOR', 'AGRUPADOR', 'AGR_DESCRICAO', AGRUPADORES, mapaAgrupadores, 'agrupadores', semDespesas)}
            </div>
            <div className="row g-1 mb-1">
                <PettFieldCheck size="col-12" label="Desconsiderar as contas geradas pelas compras (já estão no CMV)" name="SEMCOMPRAS" value={!!filtros.SEMCOMPRAS} set={setFiltros} disabled={semDespesas}/>
                <PettFieldCheck size="col-12" label="Considerar juros, multas e descontos das contas pagas e recebidas" name="FINANCEIRO" value={!!filtros.FINANCEIRO} set={setFiltros}/>
            </div>

            <div className="fw-bold mt-3 mb-1">Percentuais sobre a receita (vendas menos devoluções)</div>
            <div className="row g-1 mb-1">
                {percentual('% ICMS', 'ICMS')}
                {percentual('% PIS', 'PIS')}
                {percentual('% COFINS', 'COFINS')}
                {percentual('% CUSTO FIXO', 'CUSTOFIXO')}
                {percentual('% IRPJ', 'IRPJ')}
                {percentual('% CSLL', 'CSLL')}
            </div>
            <div className="small">ICMS, PIS e COFINS em branco: usa os valores calculados nas vendas.</div>
            <div className="small">Não lance no contas a pagar as despesas já cobertas pelo custo fixo.</div>

            <PettIf condicional={linhas.length > 0}>
                <PettGrid className="mt-3 mb-5" listagem={linhas}>
                    <PettColumn field="DESCRICAO" header="Descrição" body={bodyDescricao}></PettColumn>
                    <PettColumn field="VALOR" header="Valor (R$)" body={bodyValor} align="right" alignHeader="right"></PettColumn>
                    <PettColumn field="PERCENTUAL" header="% Receita" body={bodyPercentual} align="right" alignHeader="right"></PettColumn>
                </PettGrid>
            </PettIf>
        </ColunaCentral>
        <Rodape/>

        <ProdutosLoc showModal={loc==='produtos'} onCloseModal={(data) => { selecionar(data, setFiltros, mapaProdutos); setLoc(''); }}/>
        <GruposLoc showModal={loc==='grupos'} onCloseModal={(data) => { selecionar(data, setFiltros, mapaGrupos); setLoc(''); }}/>
        <FamiliasLoc showModal={loc==='familias'} onCloseModal={(data) => { selecionar(data, setFiltros, mapaFamilias); setLoc(''); }}/>
        <MarcasLoc showModal={loc==='marcas'} onCloseModal={(data) => { selecionar(data, setFiltros, mapaMarcas); setLoc(''); }}/>
        <FornecedoresLoc showModal={loc==='fornecedores'} onCloseModal={(data) => { selecionar(data, setFiltros, mapaFornecedores); setLoc(''); }}/>
        <DespesasLoc showModal={loc==='despesas'} onCloseModal={(data) => { selecionar(data, setFiltros, mapaDespesas); setLoc(''); }}/>
        <AgrupadoresLoc showModal={loc==='agrupadores'} onCloseModal={(data) => { selecionar(data, setFiltros, mapaAgrupadores); setLoc(''); }}/>
    </>
}

export default Dre;
