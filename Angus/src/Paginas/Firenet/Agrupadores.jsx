//Atualizacoes:
//2026.11.29 - Botao Relatorios com menu (os 3 relatorios do AgrupadoresRel do Firenet, rel01..rel03 do Phill).
//2026.12.17 - Abre com a ultima pesquisa do usuario e grava a pesquisa ao pesquisar e ao limpar (usePesquisaSalva, tabela SQLS).
import { useContext, useEffect } from 'react';

import { PettButton } from 'pett-componentes';
import { PettColumn } from 'pett-componentes';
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
import { formatarDataStr, formatarDataStr2 } from '../../Funcoes';

function Agrupadores() {
    const { logout } = useContext(AuthContext);
    const { listagem, setListagem, carregando, carregarMais, final, listar, erro } = useListagem('firenet/agrupadores', 'Agrupadores listar', logout);
    const { imprimir } = useRelatorio('firenet/agrupadores', 'Agrupadores imprimir');

    // relatorios do AgrupadoresRel do Firenet: sem filtros, por isso direto no menu do botao.
    const menuRelatorios = [
        { rotulo: 'Agrupadores',            onClick: () => imprimir({ op: 'rel01' }) },
        { rotulo: 'Agrupadores e receitas', onClick: () => imprimir({ op: 'rel02' }) },
        { rotulo: 'Agrupadores e despesas', onClick: () => imprimir({ op: 'rel03' }) },
    ];
    const { pesquisa, setPesquisa, carregarPesquisa, gravarPesquisa } = usePesquisaSalva('Agrupadores', { AGR_CODIGO: '', AGR_DESCRICAO: '' });
    const vazio = { AGR_CODIGO: '', AGR_DESCRICAO: '', AGR_DTCADASTRO: '' }
    const {
        cancelarEdicao,
        cancelarInsercao,
        carregandoRegistro,
        disableFields,
        editar,
        excluir,
        inserir,
        operacao, 
        registro: agrupador,
        salvar,
        setOperacao,
        setRegistro: setAgrupador,
        visualizar,
    } = useTabela('firenet/agrupadores', vazio, 'AGR_CODIGO', 'AGR_DESCRICAO');
    
    // Handlers que chamam os métodos do Hook passando contexto local
    const hSalvar    = () => salvar(listagem, setListagem);
    const hExcluir   = () => excluir(agrupador, () => listar(pesquisa, true));
    const hEditar    = () => editar(agrupador);
    const hListagem  = () => setOperacao('listar');
    const hPesquisar = () => { setOperacao('listar'); gravarPesquisa(pesquisa); listar(pesquisa, true); }

    useEffect(() => {
        listar(carregarPesquisa(), true);  
    },[]);

    function reset() {
        const pesquisaVazia = { AGR_CODIGO: '', AGR_DESCRICAO: '' };
        setPesquisa(pesquisaVazia);
        gravarPesquisa(pesquisaVazia);
        listar(pesquisaVazia, true);
    };

    const onRowSelect = (event) => {
        visualizar(event.AGR_CODIGO);
    };

    return <>
        <BarraSuperior />
        <BarraOpcoes titulo="Cadastro de Agrupadores" linkBack="/">
            <PettButton caption="Localizar" icone="search"    click={hListagem}        condicional={operacao==="visualizar"}/>
            <PettButton caption="Novo"      icone="plus"      click={inserir}          condicional={operacao==="visualizar" || operacao==="listar"}/>
            <PettButton caption="Excluir"   icone="minus"     click={hExcluir}         condicional={operacao==="visualizar"}/>
            <PettButton caption="Editar"    icone="pencil"    click={hEditar}          condicional={operacao==="visualizar"}/>
            <PettButton caption="Relatórios" icone="print"    menu={menuRelatorios}    condicional={operacao==="visualizar" || operacao==="listar"}/>
            <PettButton caption="Salvar"    icone="checkmark" click={hSalvar}          condicional={operacao==="inserir" || operacao==="atualizar"}/>
            <PettButton caption="Cancelar"  icone="cancel"    click={cancelarInsercao} condicional={operacao==="inserir"}/>
            <PettButton caption="Cancelar"  icone="cancel"    click={cancelarEdicao}   condicional={operacao==="atualizar"}/>
            <AtualizadoPor usuario={agrupador.AGR_USUARIO} data={agrupador.AGR_DTATUALIZACAO} hora={agrupador.AGR_HRATUALIZACAO} condicional={operacao==="visualizar"}/>
        </BarraOpcoes>
       
        <PettIf condicional={operacao==="inserir" || operacao==="atualizar" || operacao==="visualizar"}>
            <ColunaCentral left="false" right="false" className="container-fluid pt-3">
                <Loading status={carregandoRegistro}/>
                <PettIf condicional={!carregandoRegistro}>
                    <div className="row g-1">
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="CÓDIGO" name="AGR_CODIGO" value={agrupador.AGR_CODIGO} readOnly disabled/>
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="DATA CADASTRO" name="AGR_DTCADASTRO" value={formatarDataStr(agrupador.AGR_DTCADASTRO)} readOnly disabled/>
                        <PettFieldText size="col-lg-6 col-md-6 col-sm-12" label="DESCRIÇÃO" name="AGR_DESCRICAO" value={agrupador.AGR_DESCRICAO} set={setAgrupador} readOnly={disableFields} disabled={disableFields}/>
                    </div>
                </PettIf>
            </ColunaCentral>
        </PettIf>

        <PettIf condicional={operacao==="listar" || operacao===""}>
            <ColunaCentral left="false" right="false" className="container-fluid pt-3">
                <div className="row mb-2 g-1">
                    <PettFieldText size="col-lg-2 col-md-2 col-sm-12" label="CÓDIGO" name="AGR_CODIGO" value={pesquisa.AGR_CODIGO} set={setPesquisa}/>
                    <PettFieldText size="col-lg-10 col-md-10 col-sm-12" label="DESCRIÇÃO" name="AGR_DESCRICAO" value={pesquisa.AGR_DESCRICAO} set={setPesquisa}/>
                </div>

                <div className="box shadow-sm">
                    <PettButton caption="Pesquisar" icone="search" click={hPesquisar} />
                    <PettButton caption="Limpar" icone="reset" click={reset} />
                </div>

                <PettGrid className="mt-4" listagem={listagem} rowSelect={onRowSelect}>
                    <PettColumn field="AGR_CODIGO" header="Código" sortable ></PettColumn>
                    <PettColumn field="AGR_DESCRICAO" header="Descrição" sortable ></PettColumn>
                    <PettColumn field="AGR_DTCADASTRO" header="Dt. Cadastro" body={(rowData) => formatarDataStr2(rowData,'AGR_DTCADASTRO')} sortable align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="AGR_DTATUALIZACAO" header="Dt. Atualização" body={(rowData) => formatarDataStr2(rowData,'AGR_DTATUALIZACAO')} sortable align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="AGR_USUARIO" header="Atualizado Por" sortable ></PettColumn>
                </PettGrid>
                <Sentinela onIntersect={() => carregarMais(operacao, pesquisa)} carregando={carregando} final={final} length={listagem.length} erro={erro} />
            </ColunaCentral>
        </PettIf>
        <Rodape />
    </>
}

export default Agrupadores;