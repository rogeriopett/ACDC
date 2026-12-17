//Atualizacoes:
//2026.12.16 - Criada a partir do FormFrotas do Firenet (rota firenet/frotas do Phill), com o Imprimir (op=relatorio, todas as frotas).
//2026.12.17 - Abre com a ultima pesquisa do usuario e grava a pesquisa ao pesquisar e ao limpar (usePesquisaSalva, tabela SQLS).
import { useContext, useEffect } from 'react';

import { PettButton } from 'pett-componentes';
import { PettColumn } from 'pett-componentes';
import { PettFieldDrop } from 'pett-componentes';
import { PettFieldFloat } from 'pett-componentes';
import { PettFieldMask } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettGrid } from 'pett-componentes';
import { PettIf } from 'pett-componentes';

import { AuthContext } from '../../Contextos/Auth';
import { useListagem } from '../../Hooks/useListagem';
import { usePesquisaSalva } from '../../Hooks/usePesquisaSalva';
import { useRelatorio } from '../../Hooks/useRelatorio';
import { useTabela } from '../../Hooks/useTabela';
import AtualizadoPor from '../../Componentes/AtualizadoPor';
import BarraOpcoes from '../../Componentes/BarraOpcoes';
import BarraSuperior from '../../Componentes/BarraSuperior';
import ColunaCentral from '../../Componentes/ColunaCentral';
import Loading from '../../Componentes/Loading';
import Rodape from '../../Componentes/Rodape';
import Sentinela from '../../Componentes/Sentinela';
import { selectAtivoInativo, selectTipoCarroceria, selectTipoPropriedade, selectTipoProprietario, selectTipoRodado, selectTipoVeiculo } from '../../Combox';
import { formatarDataStr, formatarDataStr2 } from '../../Funcoes';

const statusPesquisa = [{ value: '', label: 'TODOS' }, ...selectAtivoInativo];

const pesquisaVazia = { FRO_CODIGO: '', FRO_PLACA: '', FRO_DESCRICAO: '', FRO_MARCA: '', FRO_MODELO: '', FRO_STATUS: 'A' };

// padroes do TBFrotasAfterInsert do Firenet.
const vazio = {
    FRO_CODIGO: '',
    FRO_DTCADASTRO: '',
    FRO_PLACA: '',
    FRO_DESCRICAO: '',
    FRO_MARCA: '',
    FRO_MODELO: '',
    FRO_ANOFAB: '',
    FRO_ANOMOD: '',
    FRO_CIDADE: '',
    FRO_ESTADO: '',
    FRO_RENAVAM: '',
    FRO_RNTRC: '',
    FRO_STATUS: 'A',
    FRO_TARA: 0,
    FRO_CAPACIDADEKG: 0,
    FRO_CAPACIDADEM3: 0,
    FRO_TIPOVEICULO: '0 - TRACAO',
    FRO_TIPORODADO: '00 - NAO APLICAVEL',
    FRO_TIPOCARROCERIA: '00 - NAO APLICAVEL',
    FRO_TIPOPROPRIEDADE: 'P - PROPRIO',
    FRO_NOME: '',
    FRO_CNPJ: '',
    FRO_CPF: '',
    FRO_IE: '',
    FRO_ESTADOPROPRIETARIO: '',
    FRO_TIPOPROPRIETARIO: '0 - TAC AGREGADO',
};

// Campos enviados ao salvar.
const transformarDados = (dados) => ({
    FRO_CODIGO: dados.FRO_CODIGO || '',
    FRO_PLACA: dados.FRO_PLACA || '',
    FRO_DESCRICAO: dados.FRO_DESCRICAO || '',
    FRO_MARCA: dados.FRO_MARCA || '',
    FRO_MODELO: dados.FRO_MODELO || '',
    FRO_ANOFAB: dados.FRO_ANOFAB || '',
    FRO_ANOMOD: dados.FRO_ANOMOD || '',
    FRO_CIDADE: dados.FRO_CIDADE || '',
    FRO_ESTADO: dados.FRO_ESTADO || '',
    FRO_RENAVAM: dados.FRO_RENAVAM || '',
    FRO_RNTRC: dados.FRO_RNTRC || '',
    FRO_STATUS: dados.FRO_STATUS || '',
    FRO_TARA: dados.FRO_TARA ?? 0,
    FRO_CAPACIDADEKG: dados.FRO_CAPACIDADEKG ?? 0,
    FRO_CAPACIDADEM3: dados.FRO_CAPACIDADEM3 ?? 0,
    FRO_TIPOVEICULO: dados.FRO_TIPOVEICULO || '',
    FRO_TIPORODADO: dados.FRO_TIPORODADO || '',
    FRO_TIPOCARROCERIA: dados.FRO_TIPOCARROCERIA || '',
    FRO_TIPOPROPRIEDADE: dados.FRO_TIPOPROPRIEDADE || '',
    FRO_NOME: dados.FRO_NOME || '',
    FRO_CNPJ: dados.FRO_CNPJ || '',
    FRO_CPF: dados.FRO_CPF || '',
    FRO_IE: dados.FRO_IE || '',
    FRO_ESTADOPROPRIETARIO: dados.FRO_ESTADOPROPRIETARIO || '',
    FRO_TIPOPROPRIETARIO: dados.FRO_TIPOPROPRIETARIO || '',
});

const textoStatus = (rowData) => rowData.FRO_STATUS==='I' ? 'INATIVO' : 'ATIVO';

function Frotas() {
    const { logout } = useContext(AuthContext);
    const { imprimir } = useRelatorio('firenet/frotas', 'Frotas imprimir');
    const { listagem, setListagem, carregando, carregarMais, final, listar, erro } = useListagem('firenet/frotas', 'Frotas listar', logout);
    const { pesquisa, setPesquisa, carregarPesquisa, gravarPesquisa } = usePesquisaSalva('Frotas', pesquisaVazia);

    const {
        cancelarEdicao,
        cancelarInsercao,
        carregandoRegistro,
        disableFields,
        editar,
        excluir,
        inserir,
        operacao,
        registro: frota,
        salvar,
        setOperacao,
        setRegistro: setFrota,
        visualizar,
    } = useTabela('firenet/frotas', vazio, 'FRO_CODIGO', 'FRO_DESCRICAO', transformarDados);

    // Handlers que chamam os métodos do Hook passando contexto local
    const hSalvar    = () => salvar(listagem, setListagem);
    const hExcluir   = () => excluir(frota, () => listar(pesquisa, true));
    const hEditar    = () => editar(frota);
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
        visualizar(event.FRO_CODIGO);
    };

    const localizarKeyDown = (e) => {
        if (e.keyCode === 13) hPesquisar();
    };

    return <>
        <BarraSuperior />
        <BarraOpcoes titulo="Cadastro de Frotas" linkBack="/">
            <PettButton caption="Localizar" icone="search"    click={hListagem}        condicional={operacao==="visualizar"}/>
            <PettButton caption="Novo"      icone="plus"      click={inserir}          condicional={operacao==="visualizar" || operacao==="listar"}/>
            <PettButton caption="Excluir"   icone="minus"     click={hExcluir}         condicional={operacao==="visualizar"}/>
            <PettButton caption="Editar"    icone="pencil"    click={hEditar}          condicional={operacao==="visualizar"}/>
            <PettButton caption="Salvar"    icone="checkmark" click={hSalvar}          condicional={operacao==="inserir" || operacao==="atualizar"}/>
            <PettButton caption="Cancelar"  icone="cancel"    click={cancelarInsercao} condicional={operacao==="inserir"}/>
            <PettButton caption="Cancelar"  icone="cancel"    click={cancelarEdicao}   condicional={operacao==="atualizar"}/>
            <PettButton caption="Imprimir"  icone="print"     click={() => imprimir()} condicional={operacao==="visualizar" || operacao==="listar" || operacao===""}/>
            <AtualizadoPor usuario={frota.FRO_USUARIO} data={frota.FRO_DTATUALIZACAO} hora={frota.FRO_HRATUALIZACAO} condicional={operacao==="visualizar"}/>
        </BarraOpcoes>

        <PettIf condicional={operacao==="inserir" || operacao==="atualizar" || operacao==="visualizar"}>
            <ColunaCentral left="false" right="false" className="container-fluid pt-3">
                <Loading status={carregandoRegistro}/>
                <PettIf condicional={!carregandoRegistro}>
                    <div className="row g-1 mb-1">
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="CÓDIGO" name="FRO_CODIGO" value={frota.FRO_CODIGO} readOnly disabled/>
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="DATA CADASTRO" name="FRO_DTCADASTRO" value={formatarDataStr(frota.FRO_DTCADASTRO)} readOnly disabled/>
                        <PettFieldMask size="col-lg-2 col-md-3 col-sm-6" label="PLACA" name="FRO_PLACA" value={frota.FRO_PLACA} set={setFrota} mask="aaa-9*99" upper readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldDrop size="col-lg-2 col-md-3 col-sm-6" label="STATUS" name="FRO_STATUS" value={frota.FRO_STATUS} set={setFrota} options={selectAtivoInativo} readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldDrop size="col-lg-4 col-md-6 col-sm-12" label="TIPO PROPRIEDADE" name="FRO_TIPOPROPRIEDADE" value={frota.FRO_TIPOPROPRIEDADE} set={setFrota} options={selectTipoPropriedade} readOnly={disableFields} disabled={disableFields}/>
                    </div>
                    <div className="row g-1 mb-1">
                        <PettFieldText size="col-lg-6 col-md-12 col-sm-12" label="DESCRIÇÃO" name="FRO_DESCRICAO" value={frota.FRO_DESCRICAO} set={setFrota} length="50" readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldText size="col-lg-3 col-md-6 col-sm-6" label="MARCA" name="FRO_MARCA" value={frota.FRO_MARCA} set={setFrota} length="30" readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldText size="col-lg-3 col-md-6 col-sm-6" label="MODELO" name="FRO_MODELO" value={frota.FRO_MODELO} set={setFrota} length="30" readOnly={disableFields} disabled={disableFields}/>
                    </div>
                    <div className="row g-1 mb-1">
                        <PettFieldText size="col-lg-1 col-md-2 col-sm-3" label="ANO FAB." name="FRO_ANOFAB" value={frota.FRO_ANOFAB} set={setFrota} length="4" keyfilter="int" readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldText size="col-lg-1 col-md-2 col-sm-3" label="ANO MOD." name="FRO_ANOMOD" value={frota.FRO_ANOMOD} set={setFrota} length="4" keyfilter="int" readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldText size="col-lg-3 col-md-4 col-sm-6" label="CIDADE" name="FRO_CIDADE" value={frota.FRO_CIDADE} set={setFrota} length="40" readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldText size="col-lg-1 col-md-2 col-sm-3" label="UF" name="FRO_ESTADO" value={frota.FRO_ESTADO} set={setFrota} length="2" upper readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldText size="col-lg-3 col-md-6 col-sm-6" label="RENAVAM" name="FRO_RENAVAM" value={frota.FRO_RENAVAM} set={setFrota} length="11" keyfilter="int" readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldText size="col-lg-3 col-md-6 col-sm-6" label="RNTRC" name="FRO_RNTRC" value={frota.FRO_RNTRC} set={setFrota} length="8" keyfilter="int" readOnly={disableFields} disabled={disableFields}/>
                    </div>
                    <div className="row g-1 mb-1">
                        <PettFieldFloat size="col-lg-2 col-md-4 col-sm-4" label="TARA EM KG" name="FRO_TARA" value={frota.FRO_TARA} set={setFrota} readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldFloat size="col-lg-2 col-md-4 col-sm-4" label="CAPACIDADE EM KG" name="FRO_CAPACIDADEKG" value={frota.FRO_CAPACIDADEKG} set={setFrota} readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldFloat size="col-lg-2 col-md-4 col-sm-4" label="CAPACIDADE EM M3" name="FRO_CAPACIDADEM3" value={frota.FRO_CAPACIDADEM3} set={setFrota} readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldDrop size="col-lg-2 col-md-4 col-sm-12" label="TIPO VEÍCULO" name="FRO_TIPOVEICULO" value={frota.FRO_TIPOVEICULO} set={setFrota} options={selectTipoVeiculo} readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldDrop size="col-lg-2 col-md-4 col-sm-6" label="TIPO RODADO" name="FRO_TIPORODADO" value={frota.FRO_TIPORODADO} set={setFrota} options={selectTipoRodado} readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldDrop size="col-lg-2 col-md-4 col-sm-6" label="TIPO CARROCERIA" name="FRO_TIPOCARROCERIA" value={frota.FRO_TIPOCARROCERIA} set={setFrota} options={selectTipoCarroceria} readOnly={disableFields} disabled={disableFields}/>
                    </div>

                    <h6 className="mt-3">Proprietário</h6>
                    <div className="row g-1 mb-1">
                        <PettFieldText size="col-lg-6 col-md-12 col-sm-12" label="NOME" name="FRO_NOME" value={frota.FRO_NOME} set={setFrota} length="60" readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldMask size="col-lg-3 col-md-6 col-sm-6" label="CNPJ" name="FRO_CNPJ" value={frota.FRO_CNPJ} set={setFrota} mask="99.999.999/9999-99" readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldMask size="col-lg-3 col-md-6 col-sm-6" label="CPF" name="FRO_CPF" value={frota.FRO_CPF} set={setFrota} mask="999.999.999-99" readOnly={disableFields} disabled={disableFields}/>
                    </div>
                    <div className="row g-1 mb-1">
                        <PettFieldText size="col-lg-3 col-md-6 col-sm-6" label="INSC. ESTADUAL" name="FRO_IE" value={frota.FRO_IE} set={setFrota} length="20" readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldText size="col-lg-1 col-md-2 col-sm-6" label="UF" name="FRO_ESTADOPROPRIETARIO" value={frota.FRO_ESTADOPROPRIETARIO} set={setFrota} length="2" upper readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldDrop size="col-lg-3 col-md-4 col-sm-12" label="TIPO PROPRIETÁRIO" name="FRO_TIPOPROPRIETARIO" value={frota.FRO_TIPOPROPRIETARIO} set={setFrota} options={selectTipoProprietario} readOnly={disableFields} disabled={disableFields}/>
                    </div>
                </PettIf>
            </ColunaCentral>
        </PettIf>

        <PettIf condicional={operacao==="listar" || operacao===""}>
            <ColunaCentral left="false" right="false" className="container-fluid pt-3">
                <div className="row mb-2 g-1">
                    <PettFieldText size="col-lg-1 col-md-2 col-sm-12" label="CÓDIGO" name="FRO_CODIGO" value={pesquisa.FRO_CODIGO} set={setPesquisa} keyfilter="int" onKeyDown={localizarKeyDown}/>
                    <PettFieldText size="col-lg-2 col-md-2 col-sm-12" label="PLACA" name="FRO_PLACA" value={pesquisa.FRO_PLACA} set={setPesquisa} upper onKeyDown={localizarKeyDown}/>
                    <PettFieldText size="col-lg-3 col-md-4 col-sm-12" label="DESCRIÇÃO" name="FRO_DESCRICAO" value={pesquisa.FRO_DESCRICAO} set={setPesquisa} onKeyDown={localizarKeyDown}/>
                    <PettFieldText size="col-lg-2 col-md-2 col-sm-12" label="MARCA" name="FRO_MARCA" value={pesquisa.FRO_MARCA} set={setPesquisa} onKeyDown={localizarKeyDown}/>
                    <PettFieldText size="col-lg-2 col-md-2 col-sm-12" label="MODELO" name="FRO_MODELO" value={pesquisa.FRO_MODELO} set={setPesquisa} onKeyDown={localizarKeyDown}/>
                    <PettFieldDrop size="col-lg-2 col-md-3 col-sm-12" label="STATUS" name="FRO_STATUS" value={pesquisa.FRO_STATUS} set={setPesquisa} options={statusPesquisa}/>
                </div>

                <div className="box shadow-sm">
                    <PettButton caption="Pesquisar" icone="search" click={hPesquisar} />
                    <PettButton caption="Limpar" icone="reset" click={reset} />
                </div>

                <PettGrid className="mt-4" listagem={listagem} rowSelect={onRowSelect}>
                    <PettColumn field="FRO_CODIGO" header="Código" sortable></PettColumn>
                    <PettColumn field="FRO_PLACA" header="Placa" sortable></PettColumn>
                    <PettColumn field="FRO_DESCRICAO" header="Descrição" sortable></PettColumn>
                    <PettColumn field="FRO_MARCA" header="Marca" sortable></PettColumn>
                    <PettColumn field="FRO_MODELO" header="Modelo" sortable></PettColumn>
                    <PettColumn field="FRO_ANOFAB" header="Ano Fab." sortable align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="FRO_RNTRC" header="RNTRC" sortable></PettColumn>
                    <PettColumn field="FRO_TIPOPROPRIEDADE" header="Propriedade" sortable></PettColumn>
                    <PettColumn field="FRO_STATUS" header="Status" body={textoStatus} sortable align="center" alignHeader="center"></PettColumn>
                </PettGrid>
                <Sentinela onIntersect={() => carregarMais(operacao, pesquisa)} carregando={carregando} final={final} length={listagem.length} erro={erro} />
            </ColunaCentral>
        </PettIf>
        <Rodape />
    </>
}

export default Frotas;
