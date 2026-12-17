//Atualizacoes:
//2026.12.01 - Criada a partir do FormMensalidades do Firenet (rota firenet/mensalidades do Phill), com os relatorios do MensalidadesRel. Gerar contas a receber/boletos fica para depois.
//2026.12.01 - Coluna Status da listagem com PettSwitch para ativar/inativar (op alterarstatus).
//2026.12.01 - Botao Gerar: abre o MensalidadesGerar (pre-visualizacao das mensalidades do mes).
//2026.12.17 - Abre com a ultima pesquisa do usuario e grava a pesquisa ao pesquisar e ao limpar (usePesquisaSalva, tabela SQLS).
import { useContext, useEffect, useState } from 'react';

import { PettButton } from 'pett-componentes';
import { PettColumn } from 'pett-componentes';
import { PettFieldDrop } from 'pett-componentes';
import { PettFieldLoc } from 'pett-componentes';
import { PettFieldMoney } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettGrid } from 'pett-componentes';
import { PettIf } from 'pett-componentes';
import { PettSwitch } from 'pett-componentes';

import Api from '../../Api';
import { AuthContext } from '../../Contextos/Auth';
import { useListagem } from '../../Hooks/useListagem';
import { usePesquisaSalva } from '../../Hooks/usePesquisaSalva';
import { useLocalizar, CLIENTES, CONTAS, RECEITAS } from '../../Hooks/useLocalizar';
import { useTabela } from '../../Hooks/useTabela';
import AtualizadoPor from '../../Componentes/AtualizadoPor';
import BarraOpcoes from '../../Componentes/BarraOpcoes';
import BarraSuperior from '../../Componentes/BarraSuperior';
import ClientesLoc from '../../Componentes/Localizadores/ClientesLoc';
import ColunaCentral from '../../Componentes/ColunaCentral';
import ContasLoc from '../../Componentes/Localizadores/ContasLoc';
import Loading from '../../Componentes/Loading';
import MensalidadesGerar from './MensalidadesGerar';
import MensalidadesRel from './MensalidadesRel';
import ReceitasLoc from '../../Componentes/Localizadores/ReceitasLoc';
import Rodape from '../../Componentes/Rodape';
import Sentinela from '../../Componentes/Sentinela';
import { selectAtivoInativo, selectDiaVencimento, selectPeriodoMensalidade, selectTipoDocto } from '../../Combox';
import { formatarDataStr, formatarDataStr2, formatarMoeda, tratarCatch } from '../../Funcoes';

const mapaClientes = { MNS_CLIENTE: 'CLI_CODIGO', CLI_NOME: 'CLI_NOME' };
const mapaContas   = { MNS_CONTA: 'CON_CODIGO', CON_NOME: 'CON_NOME' };
const mapaReceitas = { MNS_RECEITA: 'REC_CODIGO', REC_DESCRICAO: 'REC_DESCRICAO' };

const statusPesquisa = [{ value: '', label: 'TODOS' }, ...selectAtivoInativo];

// dia de vencimento: 1 a 28, como no Firenet (o selectDiaVencimento comeca no 0).
const diasVencimento = selectDiaVencimento.filter((dia) => dia.value !== '0');

const pesquisaVazia = { MNS_CODIGO: '', MNS_CLIENTE: '', CLI_NOME: '', MNS_DESCRICAO: '', MNS_STATUS: '' };

// padroes do AfterInsert da TBMensalidades do Firenet.
const vazio = {
    MNS_CODIGO: '',
    MNS_DTCADASTRO: '',
    MNS_DESCRICAO: '',
    MNS_CLIENTE: '',
    CLI_NOME: '',
    MNS_CONTA: '',
    CON_NOME: '',
    MNS_RECEITA: '',
    REC_DESCRICAO: '',
    MNS_TIPODOCTO: 'BOLETO',
    MNS_PERIODO: 'MENSAL',
    MNS_VENCIMENTO: '10',
    MNS_VALOR: 0,
    MNS_STATUS: 'A',
};

// Campos enviados ao salvar.
const transformarDados = (dados) => ({
    MNS_CODIGO: dados.MNS_CODIGO || '',
    MNS_DESCRICAO: dados.MNS_DESCRICAO || '',
    MNS_CLIENTE: dados.MNS_CLIENTE || '',
    MNS_CONTA: dados.MNS_CONTA || '',
    MNS_RECEITA: dados.MNS_RECEITA || '',
    MNS_TIPODOCTO: dados.MNS_TIPODOCTO || '',
    MNS_PERIODO: dados.MNS_PERIODO || '',
    MNS_VENCIMENTO: dados.MNS_VENCIMENTO || '',
    MNS_VALOR: dados.MNS_VALOR ?? 0,
    MNS_STATUS: dados.MNS_STATUS || '',
});

function Mensalidades() {
    const { logout, empresaSelecionada } = useContext(AuthContext);
    const { localizar, selecionar } = useLocalizar();
    const { listagem, setListagem, carregando, carregarMais, final, listar, erro } = useListagem('firenet/mensalidades', 'Mensalidades listar', logout);
    const { pesquisa, setPesquisa, carregarPesquisa, gravarPesquisa } = usePesquisaSalva('Mensalidades', pesquisaVazia);
    const [ showClientesLoc, setShowClientesLoc ] = useState(false);
    const [ showContasLoc, setShowContasLoc ] = useState(false);
    const [ showReceitasLoc, setShowReceitasLoc ] = useState(false);
    const [ showRelatorios, setShowRelatorios ] = useState(false);
    const [ showGerar, setShowGerar ] = useState(false);

    const {
        cancelarEdicao,
        cancelarInsercao,
        carregandoRegistro,
        disableFields,
        editar,
        excluir,
        inserir,
        operacao,
        registro: mensalidade,
        salvar,
        setOperacao,
        setRegistro: setMensalidade,
        visualizar,
    } = useTabela('firenet/mensalidades', vazio, 'MNS_CODIGO', 'CLI_NOME', transformarDados);

    // Handlers que chamam os métodos do Hook passando contexto local
    const hSalvar    = () => salvar(listagem, setListagem);
    const hExcluir   = () => excluir(mensalidade, () => listar(pesquisa, true));
    const hEditar    = () => editar(mensalidade);
    const hListagem  = () => setOperacao('listar');
    const hPesquisar = () => { setOperacao('listar'); gravarPesquisa(pesquisa); listar(pesquisa, true); }

    useEffect(() => {
        listar(carregarPesquisa(), true);
    },[]);

    function reset() {
        setPesquisa(pesquisaVazia);
        gravarPesquisa(pesquisaVazia);
        listar(pesquisaVazia, true);
    };

    const onRowSelect = (event) => {
        visualizar(event.MNS_CODIGO);
    };

    // ativa/inativa pela listagem; sem acesso, o Phill devolve 403 e o tratarCatch mostra a mensagem.
    async function alterarStatus(rowData, ativo) {
        const formData = new FormData();
        formData.set('op', 'alterarstatus');
        formData.set('empresa', empresaSelecionada.value);
        formData.set('MNS_CODIGO', rowData.MNS_CODIGO);
        formData.set('MNS_STATUS', ativo ? 'A' : 'I');
        try {
            const response = await Api.post('firenet/mensalidades', formData);
            if (response.data.erro === 'S') throw response;
            const { MNS_STATUS, MNS_DTATUALIZACAO, MNS_HRATUALIZACAO, MNS_USUARIO } = response.data.msg;
            setListagem(prev => prev.map(registro => registro.MNS_CODIGO === rowData.MNS_CODIGO
                ? { ...registro, MNS_STATUS, MNS_DTATUALIZACAO, MNS_HRATUALIZACAO, MNS_USUARIO }
                : registro));
        } catch (error) {
            tratarCatch('Mensalidades alterarstatus', error, logout);
        }
    }

    // o clique no switch nao pode chegar na linha (abriria o registro).
    const bodyStatus = (rowData) => (
        <div className="d-flex justify-content-center align-items-center" onClick={(e) => e.stopPropagation()}>
            <PettSwitch checked={rowData.MNS_STATUS==='A'} onChange={(e) => alterarStatus(rowData, e.value===true)} />
        </div>
    );

    return <>
        <BarraSuperior />
        <BarraOpcoes titulo="Cadastro de Mensalidades" linkBack="/">
            <PettButton caption="Localizar"  icone="search"    click={hListagem}                      condicional={operacao==="visualizar"}/>
            <PettButton caption="Novo"       icone="plus"      click={inserir}                        condicional={operacao==="visualizar" || operacao==="listar"}/>
            <PettButton caption="Excluir"    icone="minus"     click={hExcluir}                       condicional={operacao==="visualizar"}/>
            <PettButton caption="Editar"     icone="pencil"    click={hEditar}                        condicional={operacao==="visualizar"}/>
            <PettButton caption="Gerar"      icone="eye"       click={() => setShowGerar(true)}       condicional={operacao==="visualizar" || operacao==="listar"}/>
            <PettButton caption="Relatórios" icone="print"     click={() => setShowRelatorios(true)}  condicional={operacao==="visualizar" || operacao==="listar"}/>
            <PettButton caption="Salvar"     icone="checkmark" click={hSalvar}                        condicional={operacao==="inserir" || operacao==="atualizar"}/>
            <PettButton caption="Cancelar"   icone="cancel"    click={cancelarInsercao}               condicional={operacao==="inserir"}/>
            <PettButton caption="Cancelar"   icone="cancel"    click={cancelarEdicao}                 condicional={operacao==="atualizar"}/>
            <AtualizadoPor usuario={mensalidade.MNS_USUARIO} data={mensalidade.MNS_DTATUALIZACAO} hora={mensalidade.MNS_HRATUALIZACAO} condicional={operacao==="visualizar"}/>
        </BarraOpcoes>

        <PettIf condicional={operacao==="inserir" || operacao==="atualizar" || operacao==="visualizar"}>
            <ColunaCentral left="false" right="false" className="container-fluid pt-3">
                <Loading status={carregandoRegistro}/>
                <PettIf condicional={!carregandoRegistro}>
                    <div className="row g-1 mb-1">
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-4" label="CÓDIGO" name="MNS_CODIGO" value={mensalidade.MNS_CODIGO} readOnly disabled/>
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-4" label="DATA CADASTRO" name="MNS_DTCADASTRO" value={formatarDataStr(mensalidade.MNS_DTCADASTRO)} readOnly disabled/>
                        <PettFieldDrop size="col-lg-2 col-md-3 col-sm-4" label="STATUS" name="MNS_STATUS" value={mensalidade.MNS_STATUS} set={setMensalidade} options={selectAtivoInativo} readOnly={disableFields} disabled={disableFields}/>
                    </div>
                    <div className="row g-1 mb-1">
                        <PettFieldText size="col-lg-6 col-md-9 col-sm-12" label="DESCRIÇÃO" name="MNS_DESCRICAO" value={mensalidade.MNS_DESCRICAO} set={setMensalidade} length="120" upper readOnly={disableFields} disabled={disableFields}/>
                    </div>
                    <div className="row g-1 mb-1">
                        <PettFieldLoc size="col-lg-2 col-md-3 col-sm-4" label="CLIENTE" name="MNS_CLIENTE" value={mensalidade.MNS_CLIENTE} set={setMensalidade} keyfilter="int" onClick={() => setShowClientesLoc(true)} onBlur={(e) => localizar(CLIENTES, e.target.value, setMensalidade, mapaClientes)} readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldText size="col-lg-4 col-md-6 col-sm-8" label="NOME CLIENTE" name="CLI_NOME" value={mensalidade.CLI_NOME} readOnly disabled/>
                    </div>
                    <div className="row g-1 mb-1">
                        <PettFieldLoc size="col-lg-2 col-md-3 col-sm-4" label="CONTA" name="MNS_CONTA" value={mensalidade.MNS_CONTA} set={setMensalidade} keyfilter="int" onClick={() => setShowContasLoc(true)} onBlur={(e) => localizar(CONTAS, e.target.value, setMensalidade, mapaContas)} readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldText size="col-lg-4 col-md-6 col-sm-8" label="NOME CONTA" name="CON_NOME" value={mensalidade.CON_NOME} readOnly disabled/>
                    </div>
                    <div className="row g-1 mb-1">
                        <PettFieldLoc size="col-lg-2 col-md-3 col-sm-4" label="RECEITA" name="MNS_RECEITA" value={mensalidade.MNS_RECEITA} set={setMensalidade} keyfilter="int" onClick={() => setShowReceitasLoc(true)} onBlur={(e) => localizar(RECEITAS, e.target.value, setMensalidade, mapaReceitas)} readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldText size="col-lg-4 col-md-6 col-sm-8" label="DESCRIÇÃO RECEITA" name="REC_DESCRICAO" value={mensalidade.REC_DESCRICAO} readOnly disabled/>
                    </div>
                    <div className="row g-1 mb-1">
                        <PettFieldDrop size="col-lg-2 col-md-3 col-sm-6" label="TIPO DOCTO" name="MNS_TIPODOCTO" value={mensalidade.MNS_TIPODOCTO} set={setMensalidade} options={selectTipoDocto} readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldDrop size="col-lg-2 col-md-3 col-sm-6" label="PERÍODO" name="MNS_PERIODO" value={mensalidade.MNS_PERIODO} set={setMensalidade} options={selectPeriodoMensalidade} readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldDrop size="col-lg-1 col-md-2 col-sm-4" label="DIA VECTO" name="MNS_VENCIMENTO" value={String(mensalidade.MNS_VENCIMENTO ?? '')} set={setMensalidade} options={diasVencimento} readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldMoney size="col-lg-2 col-md-3 col-sm-8" label="VALOR" name="MNS_VALOR" value={mensalidade.MNS_VALOR} set={setMensalidade} readOnly={disableFields} disabled={disableFields}/>
                    </div>
                </PettIf>
            </ColunaCentral>
        </PettIf>

        <PettIf condicional={operacao==="listar" || operacao===""}>
            <ColunaCentral left="false" right="false" className="container-fluid pt-3">
                <div className="row mb-2 g-1">
                    <PettFieldText size="col-lg-1 col-md-2 col-sm-12" label="CÓDIGO" name="MNS_CODIGO" value={pesquisa.MNS_CODIGO} set={setPesquisa} keyfilter="int"/>
                    <PettFieldText size="col-lg-1 col-md-2 col-sm-12" label="CLIENTE" name="MNS_CLIENTE" value={pesquisa.MNS_CLIENTE} set={setPesquisa} keyfilter="int"/>
                    <PettFieldText size="col-lg-3 col-md-4 col-sm-12" label="NOME CLIENTE" name="CLI_NOME" value={pesquisa.CLI_NOME} set={setPesquisa}/>
                    <PettFieldText size="col-lg-3 col-md-4 col-sm-12" label="DESCRIÇÃO" name="MNS_DESCRICAO" value={pesquisa.MNS_DESCRICAO} set={setPesquisa}/>
                    <PettFieldDrop size="col-lg-2 col-md-3 col-sm-12" label="STATUS" name="MNS_STATUS" value={pesquisa.MNS_STATUS} set={setPesquisa} options={statusPesquisa}/>
                </div>

                <div className="box shadow-sm">
                    <PettButton caption="Pesquisar" icone="search" click={hPesquisar} />
                    <PettButton caption="Limpar" icone="reset" click={reset} />
                </div>

                <PettGrid className="my-4" listagem={listagem} rowSelect={onRowSelect}>
                    <PettColumn field="MNS_CODIGO" header="Código" sortable></PettColumn>
                    <PettColumn field="MNS_CLIENTE" header="Cliente" sortable></PettColumn>
                    <PettColumn field="CLI_NOME" header="Nome" sortable></PettColumn>
                    <PettColumn field="MNS_DESCRICAO" header="Descrição" sortable></PettColumn>
                    <PettColumn field="MNS_PERIODO" header="Período" sortable></PettColumn>
                    <PettColumn field="MNS_VENCIMENTO" header="Dia Vecto" sortable align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="MNS_VALOR" header="Valor" body={(rowData) => formatarMoeda(rowData,'MNS_VALOR')} sortable align="right" alignHeader="right"></PettColumn>
                    <PettColumn field="MNS_STATUS" header="Status" body={bodyStatus} sortable align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="MNS_DTATUALIZACAO" header="Dt. Atualização" body={(rowData) => formatarDataStr2(rowData,'MNS_DTATUALIZACAO')} sortable align="center" alignHeader="center"></PettColumn>
                </PettGrid>
                <Sentinela onIntersect={() => carregarMais(operacao, pesquisa)} carregando={carregando} final={final} length={listagem.length} erro={erro} />
            </ColunaCentral>
        </PettIf>
        <Rodape />

        <ClientesLoc showModal={showClientesLoc} onCloseModal={(data) => { selecionar(data, setMensalidade, mapaClientes); setShowClientesLoc(false); }}/>
        <ContasLoc showModal={showContasLoc} onCloseModal={(data) => { selecionar(data, setMensalidade, mapaContas); setShowContasLoc(false); }}/>
        <ReceitasLoc showModal={showReceitasLoc} onCloseModal={(data) => { selecionar(data, setMensalidade, mapaReceitas); setShowReceitasLoc(false); }}/>
        <PettIf condicional={showRelatorios}>
            <MensalidadesRel showModal={showRelatorios} onCloseModal={() => setShowRelatorios(false)}/>
        </PettIf>
        <PettIf condicional={showGerar}>
            <MensalidadesGerar showModal={showGerar} onCloseModal={() => setShowGerar(false)}/>
        </PettIf>
    </>
}

export default Mensalidades;
