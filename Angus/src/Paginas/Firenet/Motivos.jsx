//Atualizacoes:
//2026.11.28 - Botao Imprimir: relatorio do Firenet (op=relatorio no Phill, todos os registros) aberto em PDF pelo hook useRelatorio.
//2026.12.17 - Badges do Bootstrap (span com className="badge") trocados pelo PettBadge.
//2026.12.17 - Abre com a ultima pesquisa do usuario e grava a pesquisa ao pesquisar e ao limpar (usePesquisaSalva, tabela SQLS).
import { useContext, useEffect } from 'react';

import { PettBadge } from 'pett-componentes';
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

function Motivos() {
    const { logout } = useContext(AuthContext);
    const { imprimir } = useRelatorio('firenet/motivos', 'Motivos imprimir');
    const { listagem, setListagem, carregando, carregarMais, final, listar, erro } = useListagem('firenet/motivos', 'Motivos listar', logout);
    const { pesquisa, setPesquisa, carregarPesquisa, gravarPesquisa } = usePesquisaSalva('Motivos', { MOT_CODIGO: '', MOT_DESCRICAO: '' });
    const vazio = { MOT_CODIGO: '', MOT_DESCRICAO: '', MOT_DTCADASTRO: '', MOT_STATUS: 'A' };

    const {
        cancelarEdicao,
        cancelarInsercao,
        carregandoRegistro,
        disableFields,
        editar,
        excluir,
        inserir,
        operacao, 
        registro: motivo,
        salvar,
        setOperacao,
        setRegistro: setMotivo,
        visualizar,
    } = useTabela('firenet/motivos', vazio, 'MOT_CODIGO', 'MOT_DESCRICAO');
    
    // Handlers que chamam os métodos do Hook passando contexto local
    const hSalvar    = () => salvar(listagem, setListagem);
    const hExcluir   = () => excluir(motivo, () => listar(pesquisa, true));
    const hEditar    = () => editar(motivo);
    const hListagem  = () => setOperacao('listar');
    const hPesquisar = () => { setOperacao('listar'); gravarPesquisa(pesquisa); listar(pesquisa, true); }

    useEffect(() => {
        listar(carregarPesquisa(), true);  
    },[]);

    function reset() {
        const pesquisaVazia = { MOT_CODIGO: '', MOT_DESCRICAO: '' };
        setPesquisa(pesquisaVazia);
        gravarPesquisa(pesquisaVazia);
        listar(pesquisaVazia, true);
    };
    
    const onRowSelect = (event) => {
        visualizar(event.MOT_CODIGO);
    };

    const bodyStatus = (rowData) => {
        return <>
            <PettIf condicional={rowData.MOT_STATUS==='A'}>
                <PettBadge variant="green">ATIVO</PettBadge>
            </PettIf>
            <PettIf condicional={rowData.MOT_STATUS==='I'}>
                <PettBadge variant="red">INATIVO</PettBadge>
            </PettIf>
        </>
    }

    return <>
        <BarraSuperior />
        <BarraOpcoes titulo="Cadastro de Motivos" linkBack="/">
            <PettButton caption="Localizar" icone="search"    click={hListagem}        condicional={operacao==="visualizar"}/>
            <PettButton caption="Novo"      icone="plus"      click={inserir}          condicional={operacao==="visualizar" || operacao==="listar"}/>
            <PettButton caption="Excluir"   icone="minus"     click={hExcluir}         condicional={operacao==="visualizar"}/>
            <PettButton caption="Editar"    icone="pencil"    click={hEditar}          condicional={operacao==="visualizar"}/>
            <PettButton caption="Salvar"    icone="checkmark" click={hSalvar}          condicional={operacao==="inserir" || operacao==="atualizar"}/>
            <PettButton caption="Cancelar"  icone="cancel"    click={cancelarInsercao} condicional={operacao==="inserir"}/>
            <PettButton caption="Cancelar"  icone="cancel"    click={cancelarEdicao}   condicional={operacao==="atualizar"}/>
            <PettButton caption="Imprimir" icone="print" click={() => imprimir()} condicional={operacao==="visualizar" || operacao==="listar" || operacao===""}/>
            <AtualizadoPor usuario={motivo.MOT_USUARIO} data={motivo.MOT_DTATUALIZACAO} hora={motivo.MOT_HRATUALIZACAO} condicional={operacao==="visualizar"}/>
        </BarraOpcoes>

        <PettIf condicional={operacao==="inserir" || operacao==="atualizar" || operacao==="visualizar"}>
            <ColunaCentral left="false" right="false" className="container-fluid pt-3">
                <Loading status={carregandoRegistro}/>
                <PettIf condicional={!carregandoRegistro}>
                    <div className="row g-1">
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="CÓDIGO" name="MOT_CODIGO" value={motivo.MOT_CODIGO} readOnly disabled />
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="DATA CADASTRO" name="MOT_DTCADASTRO" value={formatarDataStr(motivo.MOT_DTCADASTRO)} readOnly disabled />
                        <PettFieldText size="col-lg-4 col-md-3 col-sm-6" label="DESCRIÇÃO" name="MOT_DESCRICAO" value={motivo.MOT_DESCRICAO} set={setMotivo} readOnly={disableFields} disabled={disableFields} length="50"/>
                        <PettFieldDrop size="col-lg-2 col-md-3 col-sm-6" label="STATUS" name="MOT_STATUS" value={motivo.MOT_STATUS} set={setMotivo} readOnly={disableFields} disabled={disableFields} options={selectAtivoInativo} />
                    </div>
                </PettIf>
            </ColunaCentral>
        </PettIf>

        <PettIf condicional={operacao==="listar" || operacao===""}>
            <ColunaCentral left="false" right="false" className="container-fluid pt-3">
                <div className="row mb-2 g-1">
                    <PettFieldText size="col-lg-2 col-md-2 col-sm-12" label="CÓDIGO" name="MOT_CODIGO" value={pesquisa.MOT_CODIGO} set={setPesquisa} />
                    <PettFieldText size="col-lg-4 col-md-4 col-sm-12" label="DESCRIÇÃO" name="MOT_DESCRICAO" value={pesquisa.MOT_DESCRICAO} set={setPesquisa} />
                </div>

                <div className="box shadow-sm">
                    <PettButton caption="Pesquisar" icone="search" click={hPesquisar} />
                    <PettButton caption="Limpar" icone="reset" click={reset} />
                </div>

                <PettGrid className="mt-4" listagem={listagem} rowSelect={onRowSelect}>
                    <PettColumn field="MOT_CODIGO" header="Código" sortable ></PettColumn>
                    <PettColumn field="MOT_DESCRICAO" header="Descrição" sortable ></PettColumn>
                    <PettColumn field="MOT_DTCADASTRO" header="Dt. Cadastro" body={(rowData) => formatarDataStr2(rowData,'MOT_DTCADASTRO')} sortable align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="MOT_DTATUALIZACAO" header="Dt. Atualização" body={(rowData) => formatarDataStr2(rowData,'MOT_DTATUALIZACAO')} sortable align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="MOT_STATUS" header="Status" body={bodyStatus} sortable align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="MOT_USUARIO" header="Atualizado Por" sortable ></PettColumn>
                </PettGrid>
                <Sentinela onIntersect={() => carregarMais(operacao, pesquisa)} carregando={carregando} final={final} length={listagem.length} erro={erro} />
            </ColunaCentral>
        </PettIf>
        <Rodape />
    </>
}

export default Motivos;