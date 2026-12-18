//Atualizacoes:
//2026.12.18 - Criada a partir do FormSegurosTipos do Firenet (rota firenet/segurostipos do Phill, modulo Corretora), com o Imprimir (op=relatorio).
import { useContext, useEffect } from 'react';

import { PettButton } from 'pett-componentes';
import { PettColumn } from 'pett-componentes';
import { PettFieldDrop } from 'pett-componentes';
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
import { selectAtivoInativo } from '../../Combox';
import { formatarDataStr, formatarDataStr2 } from '../../Funcoes';

const statusPesquisa = [{ value: '', label: 'TODOS' }, ...selectAtivoInativo];

const pesquisaVazia = { SGT_CODIGO: '', SGT_DESCRICAO: '', SGT_STATUS: '' };

// padroes do AfterInsert da TBSegurosTipos do Firenet.
const vazio = { SGT_CODIGO: '', SGT_DESCRICAO: '', SGT_STATUS: 'A', SGT_DTCADASTRO: '' };

// Campos enviados ao salvar.
const transformarDados = (dados) => ({
    SGT_CODIGO: dados.SGT_CODIGO || '',
    SGT_DESCRICAO: dados.SGT_DESCRICAO || '',
    SGT_STATUS: dados.SGT_STATUS || '',
});

const textoStatus = (rowData) => rowData.SGT_STATUS==='I' ? 'INATIVO' : 'ATIVO';

function SegurosTipos() {
    const { logout } = useContext(AuthContext);
    const { imprimir } = useRelatorio('firenet/segurostipos', 'SegurosTipos imprimir');
    const { listagem, setListagem, carregando, carregarMais, final, listar, erro } = useListagem('firenet/segurostipos', 'SegurosTipos listar', logout);
    const { pesquisa, setPesquisa, carregarPesquisa, gravarPesquisa } = usePesquisaSalva('SegurosTipos', pesquisaVazia);

    const {
        cancelarEdicao,
        cancelarInsercao,
        carregandoRegistro,
        disableFields,
        editar,
        excluir,
        inserir,
        operacao,
        registro: tipo,
        salvar,
        setOperacao,
        setRegistro: setTipo,
        visualizar,
    } = useTabela('firenet/segurostipos', vazio, 'SGT_CODIGO', 'SGT_DESCRICAO', transformarDados);

    // Handlers que chamam os métodos do Hook passando contexto local
    const hSalvar    = () => salvar(listagem, setListagem);
    const hExcluir   = () => excluir(tipo, () => listar(pesquisa, true));
    const hEditar    = () => editar(tipo);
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
        visualizar(event.SGT_CODIGO);
    };

    return <>
        <BarraSuperior />
        <BarraOpcoes titulo="Tipos de Seguros" linkBack="/">
            <PettButton caption="Localizar" icone="search"    click={hListagem}        condicional={operacao==="visualizar"}/>
            <PettButton caption="Novo"      icone="plus"      click={inserir}          condicional={operacao==="visualizar" || operacao==="listar"}/>
            <PettButton caption="Excluir"   icone="minus"     click={hExcluir}         condicional={operacao==="visualizar"}/>
            <PettButton caption="Editar"    icone="pencil"    click={hEditar}          condicional={operacao==="visualizar"}/>
            <PettButton caption="Salvar"    icone="checkmark" click={hSalvar}          condicional={operacao==="inserir" || operacao==="atualizar"}/>
            <PettButton caption="Cancelar"  icone="cancel"    click={cancelarInsercao} condicional={operacao==="inserir"}/>
            <PettButton caption="Cancelar"  icone="cancel"    click={cancelarEdicao}   condicional={operacao==="atualizar"}/>
            <PettButton caption="Imprimir"  icone="print"     click={() => imprimir()} condicional={operacao==="visualizar" || operacao==="listar" || operacao===""}/>
            <AtualizadoPor usuario={tipo.SGT_USUARIO} data={tipo.SGT_DTATUALIZACAO} hora={tipo.SGT_HRATUALIZACAO} condicional={operacao==="visualizar"}/>
        </BarraOpcoes>

        <PettIf condicional={operacao==="inserir" || operacao==="atualizar" || operacao==="visualizar"}>
            <ColunaCentral left="false" right="false" className="container-fluid pt-3">
                <Loading status={carregandoRegistro}/>
                <PettIf condicional={!carregandoRegistro}>
                    <div className="row g-1">
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="CÓDIGO" name="SGT_CODIGO" value={tipo.SGT_CODIGO} readOnly disabled/>
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="DATA CADASTRO" name="SGT_DTCADASTRO" value={formatarDataStr(tipo.SGT_DTCADASTRO)} readOnly disabled/>
                        <PettFieldText size="col-lg-6 col-md-6 col-sm-12" label="DESCRIÇÃO" name="SGT_DESCRICAO" value={tipo.SGT_DESCRICAO} set={setTipo} length="50" readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldDrop size="col-lg-2 col-md-3 col-sm-6" label="STATUS" name="SGT_STATUS" value={tipo.SGT_STATUS} set={setTipo} options={selectAtivoInativo} readOnly={disableFields} disabled={disableFields}/>
                    </div>
                </PettIf>
            </ColunaCentral>
        </PettIf>

        <PettIf condicional={operacao==="listar" || operacao===""}>
            <ColunaCentral left="false" right="false" className="container-fluid pt-3">
                <div className="row mb-3 g-1">
                    <PettFieldText size="col-lg-2 col-md-2 col-sm-12" label="CÓDIGO" name="SGT_CODIGO" value={pesquisa.SGT_CODIGO} set={setPesquisa} keyfilter="int"/>
                    <PettFieldText size="col-lg-4 col-md-4 col-sm-12" label="DESCRIÇÃO" name="SGT_DESCRICAO" value={pesquisa.SGT_DESCRICAO} set={setPesquisa}/>
                    <PettFieldDrop size="col-lg-2 col-md-3 col-sm-12" label="STATUS" name="SGT_STATUS" value={pesquisa.SGT_STATUS} set={setPesquisa} options={statusPesquisa}/>
                </div>

                <div className="box shadow-sm">
                    <PettButton caption="Pesquisar" icone="search" click={hPesquisar} />
                    <PettButton caption="Limpar" icone="reset" click={reset} />
                </div>

                <PettGrid className="my-4" listagem={listagem} rowSelect={onRowSelect}>
                    <PettColumn field="SGT_CODIGO" header="Código" sortable></PettColumn>
                    <PettColumn field="SGT_DESCRICAO" header="Descrição" sortable></PettColumn>
                    <PettColumn field="SGT_STATUS" header="Status" body={textoStatus} sortable align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="SGT_DTATUALIZACAO" header="Dt. Atualização" body={(rowData) => formatarDataStr2(rowData,'SGT_DTATUALIZACAO')} sortable align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="SGT_USUARIO" header="Atualizado Por" sortable></PettColumn>
                </PettGrid>
                <Sentinela onIntersect={() => carregarMais(operacao, pesquisa)} carregando={carregando} final={final} length={listagem.length} erro={erro} />
            </ColunaCentral>
        </PettIf>
        <Rodape />
    </>
}

export default SegurosTipos;
