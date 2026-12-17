//Atualizacoes:
//2026.12.15 - Criada a partir do FormFeriados do Firenet (rota firenet/feriados do Phill). A data e a chave: digitada na inclusao
//             e sem mudar na edicao. Imprimir abre o FeriadosRel (periodo).
//2026.12.17 - Abre com a ultima pesquisa do usuario e grava a pesquisa ao pesquisar e ao limpar (usePesquisaSalva, tabela SQLS).
import { useContext, useEffect, useState } from 'react';

import { PettButton } from 'pett-componentes';
import { PettColumn } from 'pett-componentes';
import { PettFieldDate } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettGrid } from 'pett-componentes';
import { PettIf } from 'pett-componentes';

import { AuthContext } from '../../Contextos/Auth';
import { useListagem } from '../../Hooks/useListagem';
import { usePesquisaSalva } from '../../Hooks/usePesquisaSalva';
import { useTabela } from '../../Hooks/useTabela';
import AtualizadoPor from '../../Componentes/AtualizadoPor';
import BarraOpcoes from '../../Componentes/BarraOpcoes';
import BarraSuperior from '../../Componentes/BarraSuperior';
import ColunaCentral from '../../Componentes/ColunaCentral';
import Loading from '../../Componentes/Loading';
import Rodape from '../../Componentes/Rodape';
import Sentinela from '../../Componentes/Sentinela';
import FeriadosRel from './FeriadosRel';
import { formatarDataFb, formatarDataStr, formatarDataStr2 } from '../../Funcoes';

const pesquisaVazia = { DATAINICIAL: '', DATAFINAL: '', FRD_DESCRICAO: '' };

const vazio = { FRD_DATA: '', FRD_DESCRICAO: '', FRD_DTCADASTRO: '' };

// Campos enviados ao salvar.
const transformarDados = (dados) => ({
    FRD_DATA: formatarDataFb(dados.FRD_DATA),
    FRD_DESCRICAO: dados.FRD_DESCRICAO || '',
});

function Feriados() {
    const { logout } = useContext(AuthContext);
    const { listagem, setListagem, carregando, carregarMais, final, listar, erro } = useListagem('firenet/feriados', 'Feriados listar', logout);
    const { pesquisa, setPesquisa, carregarPesquisa, gravarPesquisa } = usePesquisaSalva('Feriados', pesquisaVazia);
    const [ showRel, setShowRel ] = useState(false);

    const {
        cancelarEdicao,
        cancelarInsercao,
        carregandoRegistro,
        disableFields,
        editar,
        excluir,
        inserir,
        operacao,
        registro: feriado,
        salvar,
        setOperacao,
        setRegistro: setFeriado,
        visualizar,
    } = useTabela('firenet/feriados', vazio, 'FRD_DATA', 'FRD_DESCRICAO', transformarDados);

    // Handlers que chamam os métodos do Hook passando contexto local
    const hSalvar    = () => salvar(listagem, setListagem);
    const hExcluir   = () => excluir(feriado, () => listar(pesquisa, true));
    const hEditar    = () => editar(feriado);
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
        visualizar(event.FRD_DATA);
    };

    return <>
        <BarraSuperior />
        <BarraOpcoes titulo="Cadastro de Feriados" linkBack="/">
            <PettButton caption="Localizar" icone="search"    click={hListagem}        condicional={operacao==="visualizar"}/>
            <PettButton caption="Novo"      icone="plus"      click={inserir}          condicional={operacao==="visualizar" || operacao==="listar"}/>
            <PettButton caption="Excluir"   icone="minus"     click={hExcluir}         condicional={operacao==="visualizar"}/>
            <PettButton caption="Editar"    icone="pencil"    click={hEditar}          condicional={operacao==="visualizar"}/>
            <PettButton caption="Salvar"    icone="checkmark" click={hSalvar}          condicional={operacao==="inserir" || operacao==="atualizar"}/>
            <PettButton caption="Cancelar"  icone="cancel"    click={cancelarInsercao} condicional={operacao==="inserir"}/>
            <PettButton caption="Cancelar"  icone="cancel"    click={cancelarEdicao}   condicional={operacao==="atualizar"}/>
            <PettButton caption="Imprimir"  icone="print"     click={() => setShowRel(true)} condicional={operacao==="visualizar" || operacao==="listar" || operacao===""}/>
            <AtualizadoPor usuario={feriado.FRD_USUARIO} data={feriado.FRD_DTATUALIZACAO} hora={feriado.FRD_HRATUALIZACAO} condicional={operacao==="visualizar"}/>
        </BarraOpcoes>

        <PettIf condicional={operacao==="inserir" || operacao==="atualizar" || operacao==="visualizar"}>
            <ColunaCentral left="false" right="false" className="container-fluid pt-3">
                <Loading status={carregandoRegistro}/>
                <PettIf condicional={!carregandoRegistro}>
                    <div className="row g-1">
                        {/* a data e a chave: digitada na inclusao e nao muda depois */}
                        <PettFieldDate size="col-lg-2 col-md-3 col-sm-6" label="DATA" name="FRD_DATA" value={feriado.FRD_DATA} set={setFeriado} readOnly={operacao!=="inserir"} disabled={operacao!=="inserir"}/>
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="DATA CADASTRO" name="FRD_DTCADASTRO" value={formatarDataStr(feriado.FRD_DTCADASTRO)} readOnly disabled/>
                        <PettFieldText size="col-lg-6 col-md-6 col-sm-12" label="DESCRIÇÃO" name="FRD_DESCRICAO" value={feriado.FRD_DESCRICAO} set={setFeriado} length="50" readOnly={disableFields} disabled={disableFields}/>
                    </div>
                </PettIf>
            </ColunaCentral>
        </PettIf>

        <PettIf condicional={operacao==="listar" || operacao===""}>
            <ColunaCentral left="false" right="false" className="container-fluid pt-3">
                <div className="row mb-2 g-1">
                    <PettFieldDate size="col-lg-2 col-md-3 col-sm-6" label="DATA INICIAL" name="DATAINICIAL" value={pesquisa.DATAINICIAL} set={setPesquisa}/>
                    <PettFieldDate size="col-lg-2 col-md-3 col-sm-6" label="DATA FINAL" name="DATAFINAL" value={pesquisa.DATAFINAL} set={setPesquisa}/>
                    <PettFieldText size="col-lg-4 col-md-6 col-sm-12" label="DESCRIÇÃO" name="FRD_DESCRICAO" value={pesquisa.FRD_DESCRICAO} set={setPesquisa}/>
                </div>

                <div className="box shadow-sm">
                    <PettButton caption="Pesquisar" icone="search" click={hPesquisar} />
                    <PettButton caption="Limpar" icone="reset" click={reset} />
                </div>

                <PettGrid className="mt-4" listagem={listagem} rowSelect={onRowSelect}>
                    <PettColumn field="FRD_DATA" header="Data" body={(rowData) => formatarDataStr2(rowData,'FRD_DATA')} sortable align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="FRD_DESCRICAO" header="Descrição" sortable></PettColumn>
                    <PettColumn field="FRD_DTATUALIZACAO" header="Dt. Atualização" body={(rowData) => formatarDataStr2(rowData,'FRD_DTATUALIZACAO')} sortable align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="FRD_USUARIO" header="Atualizado Por" sortable></PettColumn>
                </PettGrid>
                <Sentinela onIntersect={() => carregarMais(operacao, pesquisa)} carregando={carregando} final={final} length={listagem.length} erro={erro} />
            </ColunaCentral>
        </PettIf>

        <FeriadosRel showModal={showRel} onCloseModal={() => setShowRel(false)}/>
        <Rodape />
    </>
}

export default Feriados;
