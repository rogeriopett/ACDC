//Atualizacoes:
//2026.12.15 - Criada a partir do FormCursos do Firenet (rota firenet/cursos do Phill), com o Imprimir (op=relatorio, todos os cursos).
//2026.12.17 - Abre com a ultima pesquisa do usuario e grava a pesquisa ao pesquisar e ao limpar (usePesquisaSalva, tabela SQLS).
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

const pesquisaVazia = { CUR_CODIGO: '', CUR_DESCRICAO: '', CUR_STATUS: '' };

// padroes do AfterInsert da TBCursos do Firenet.
const vazio = { CUR_CODIGO: '', CUR_DESCRICAO: '', CUR_STATUS: 'A', CUR_DTCADASTRO: '' };

// Campos enviados ao salvar.
const transformarDados = (dados) => ({
    CUR_CODIGO: dados.CUR_CODIGO || '',
    CUR_DESCRICAO: dados.CUR_DESCRICAO || '',
    CUR_STATUS: dados.CUR_STATUS || '',
});

const textoStatus = (rowData) => rowData.CUR_STATUS==='I' ? 'INATIVO' : 'ATIVO';

function Cursos() {
    const { logout } = useContext(AuthContext);
    const { imprimir } = useRelatorio('firenet/cursos', 'Cursos imprimir');
    const { listagem, setListagem, carregando, carregarMais, final, listar, erro } = useListagem('firenet/cursos', 'Cursos listar', logout);
    const { pesquisa, setPesquisa, carregarPesquisa, gravarPesquisa } = usePesquisaSalva('Cursos', pesquisaVazia);

    const {
        cancelarEdicao,
        cancelarInsercao,
        carregandoRegistro,
        disableFields,
        editar,
        excluir,
        inserir,
        operacao,
        registro: curso,
        salvar,
        setOperacao,
        setRegistro: setCurso,
        visualizar,
    } = useTabela('firenet/cursos', vazio, 'CUR_CODIGO', 'CUR_DESCRICAO', transformarDados);

    // Handlers que chamam os métodos do Hook passando contexto local
    const hSalvar    = () => salvar(listagem, setListagem);
    const hExcluir   = () => excluir(curso, () => listar(pesquisa, true));
    const hEditar    = () => editar(curso);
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
        visualizar(event.CUR_CODIGO);
    };

    return <>
        <BarraSuperior />
        <BarraOpcoes titulo="Cadastro de Cursos" linkBack="/">
            <PettButton caption="Localizar" icone="search"    click={hListagem}        condicional={operacao==="visualizar"}/>
            <PettButton caption="Novo"      icone="plus"      click={inserir}          condicional={operacao==="visualizar" || operacao==="listar"}/>
            <PettButton caption="Excluir"   icone="minus"     click={hExcluir}         condicional={operacao==="visualizar"}/>
            <PettButton caption="Editar"    icone="pencil"    click={hEditar}          condicional={operacao==="visualizar"}/>
            <PettButton caption="Salvar"    icone="checkmark" click={hSalvar}          condicional={operacao==="inserir" || operacao==="atualizar"}/>
            <PettButton caption="Cancelar"  icone="cancel"    click={cancelarInsercao} condicional={operacao==="inserir"}/>
            <PettButton caption="Cancelar"  icone="cancel"    click={cancelarEdicao}   condicional={operacao==="atualizar"}/>
            <PettButton caption="Imprimir"  icone="print"     click={() => imprimir()} condicional={operacao==="visualizar" || operacao==="listar" || operacao===""}/>
            <AtualizadoPor usuario={curso.CUR_USUARIO} data={curso.CUR_DTATUALIZACAO} hora={curso.CUR_HRATUALIZACAO} condicional={operacao==="visualizar"}/>
        </BarraOpcoes>

        <PettIf condicional={operacao==="inserir" || operacao==="atualizar" || operacao==="visualizar"}>
            <ColunaCentral left="false" right="false" className="container-fluid pt-3">
                <Loading status={carregandoRegistro}/>
                <PettIf condicional={!carregandoRegistro}>
                    <div className="row g-1">
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="CÓDIGO" name="CUR_CODIGO" value={curso.CUR_CODIGO} readOnly disabled/>
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="DATA CADASTRO" name="CUR_DTCADASTRO" value={formatarDataStr(curso.CUR_DTCADASTRO)} readOnly disabled/>
                        <PettFieldText size="col-lg-6 col-md-6 col-sm-12" label="DESCRIÇÃO" name="CUR_DESCRICAO" value={curso.CUR_DESCRICAO} set={setCurso} length="50" readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldDrop size="col-lg-2 col-md-3 col-sm-6" label="STATUS" name="CUR_STATUS" value={curso.CUR_STATUS} set={setCurso} options={selectAtivoInativo} readOnly={disableFields} disabled={disableFields}/>
                    </div>
                </PettIf>
            </ColunaCentral>
        </PettIf>

        <PettIf condicional={operacao==="listar" || operacao===""}>
            <ColunaCentral left="false" right="false" className="container-fluid pt-3">
                <div className="row mb-2 g-1">
                    <PettFieldText size="col-lg-2 col-md-2 col-sm-12" label="CÓDIGO" name="CUR_CODIGO" value={pesquisa.CUR_CODIGO} set={setPesquisa} keyfilter="int"/>
                    <PettFieldText size="col-lg-4 col-md-4 col-sm-12" label="DESCRIÇÃO" name="CUR_DESCRICAO" value={pesquisa.CUR_DESCRICAO} set={setPesquisa}/>
                    <PettFieldDrop size="col-lg-2 col-md-3 col-sm-12" label="STATUS" name="CUR_STATUS" value={pesquisa.CUR_STATUS} set={setPesquisa} options={statusPesquisa}/>
                </div>

                <div className="box shadow-sm">
                    <PettButton caption="Pesquisar" icone="search" click={hPesquisar} />
                    <PettButton caption="Limpar" icone="reset" click={reset} />
                </div>

                <PettGrid className="mt-4" listagem={listagem} rowSelect={onRowSelect}>
                    <PettColumn field="CUR_CODIGO" header="Código" sortable></PettColumn>
                    <PettColumn field="CUR_DESCRICAO" header="Descrição" sortable></PettColumn>
                    <PettColumn field="CUR_STATUS" header="Status" body={textoStatus} sortable align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="CUR_DTATUALIZACAO" header="Dt. Atualização" body={(rowData) => formatarDataStr2(rowData,'CUR_DTATUALIZACAO')} sortable align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="CUR_USUARIO" header="Atualizado Por" sortable></PettColumn>
                </PettGrid>
                <Sentinela onIntersect={() => carregarMais(operacao, pesquisa)} carregando={carregando} final={final} length={listagem.length} erro={erro} />
            </ColunaCentral>
        </PettIf>
        <Rodape />
    </>
}

export default Cursos;
