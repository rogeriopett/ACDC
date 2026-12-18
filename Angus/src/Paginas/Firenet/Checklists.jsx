//Atualizacoes:
//2026.12.18 - Criada a partir do FormChecklists do Firenet (rota firenet/checklists do Phill): cadastro do checklist e, ao
//             visualizar, os itens (Incluir Item; clique na linha altera ou elimina, no modal ChecklistsItens).
import { useContext, useEffect, useState } from 'react';

import { PettButton } from 'pett-componentes';
import { PettColumn } from 'pett-componentes';
import { PettFieldDrop } from 'pett-componentes';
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
import ChecklistsItens from './ChecklistsItens';
import { selectAtivoInativo } from '../../Combox';
import { formatarDataStr, formatarDataStr2 } from '../../Funcoes';

const statusPesquisa = [{ value: '', label: 'TODOS' }, ...selectAtivoInativo];

const pesquisaVazia = { CHK_CODIGO: '', CHK_DESCRICAO: '', CHK_STATUS: '' };

// padroes do TBChecklistsAfterInsert do Firenet.
const vazio = { CHK_CODIGO: '', CHK_DESCRICAO: '', CHK_STATUS: 'A', CHK_DTCADASTRO: '', ITENS: [] };

// Campos enviados ao salvar.
const transformarDados = (dados) => ({
    CHK_CODIGO: dados.CHK_CODIGO || '',
    CHK_DESCRICAO: dados.CHK_DESCRICAO || '',
    CHK_STATUS: dados.CHK_STATUS || '',
});

const textoStatus = (status) => status==='I' ? 'INATIVO' : 'ATIVO';

function Checklists() {
    const { logout } = useContext(AuthContext);
    const { listagem, setListagem, carregando, carregarMais, final, listar, erro } = useListagem('firenet/checklists', 'Checklists listar', logout);
    const { pesquisa, setPesquisa, carregarPesquisa, gravarPesquisa } = usePesquisaSalva('Checklists', pesquisaVazia);
    const [ item, setItem ] = useState(null);   // item aberto no modal ({} = novo)

    const {
        cancelarEdicao,
        cancelarInsercao,
        carregandoRegistro,
        disableFields,
        editar,
        excluir,
        inserir,
        operacao,
        registro: checklist,
        salvar,
        setOperacao,
        setRegistro: setChecklist,
        visualizar,
    } = useTabela('firenet/checklists', vazio, 'CHK_CODIGO', 'CHK_DESCRICAO', transformarDados);

    // Handlers que chamam os métodos do Hook passando contexto local
    const hSalvar    = () => salvar(listagem, setListagem);
    const hExcluir   = () => excluir(checklist, () => listar(pesquisa, true));
    const hEditar    = () => editar(checklist);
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
        visualizar(event.CHK_CODIGO);
    };

    // o modal devolve o checklist com os itens: atualiza a tela e a quantidade de itens na listagem.
    function fecharItem(dados) {
        setItem(null);
        if (!dados) return;
        setChecklist(dados);
        setListagem((lista) => lista.map((linha) => linha.CHK_CODIGO===dados.CHK_CODIGO ? { ...linha, ITENS: (dados.ITENS ?? []).length } : linha));
    }

    return <>
        <BarraSuperior />
        <BarraOpcoes titulo="Checklists" linkBack="/">
            <PettButton caption="Localizar" icone="search"    click={hListagem}        condicional={operacao==="visualizar"}/>
            <PettButton caption="Novo"      icone="plus"      click={inserir}          condicional={operacao==="visualizar" || operacao==="listar"}/>
            <PettButton caption="Excluir"   icone="minus"     click={hExcluir}         condicional={operacao==="visualizar"}/>
            <PettButton caption="Editar"    icone="pencil"    click={hEditar}          condicional={operacao==="visualizar"}/>
            <PettButton caption="Salvar"    icone="checkmark" click={hSalvar}          condicional={operacao==="inserir" || operacao==="atualizar"}/>
            <PettButton caption="Cancelar"  icone="cancel"    click={cancelarInsercao} condicional={operacao==="inserir"}/>
            <PettButton caption="Cancelar"  icone="cancel"    click={cancelarEdicao}   condicional={operacao==="atualizar"}/>
            <AtualizadoPor usuario={checklist.CHK_USUARIO} data={checklist.CHK_DTATUALIZACAO} hora={checklist.CHK_HRATUALIZACAO} condicional={operacao==="visualizar"}/>
        </BarraOpcoes>

        <PettIf condicional={operacao==="inserir" || operacao==="atualizar" || operacao==="visualizar"}>
            <ColunaCentral left="false" right="false" className="container-fluid pt-3">
                <Loading status={carregandoRegistro}/>
                <PettIf condicional={!carregandoRegistro}>
                    <div className="row g-1 mb-1">
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="CÓDIGO" name="CHK_CODIGO" value={checklist.CHK_CODIGO} readOnly disabled/>
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="DATA CADASTRO" name="CHK_DTCADASTRO" value={formatarDataStr(checklist.CHK_DTCADASTRO)} readOnly disabled/>
                        <PettFieldText size="col-lg-6 col-md-6 col-sm-12" label="DESCRIÇÃO" name="CHK_DESCRICAO" value={checklist.CHK_DESCRICAO} set={setChecklist} length="50" readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldDrop size="col-lg-2 col-md-3 col-sm-6" label="STATUS" name="CHK_STATUS" value={checklist.CHK_STATUS} set={setChecklist} options={selectAtivoInativo} readOnly={disableFields} disabled={disableFields}/>
                    </div>

                    <PettIf condicional={operacao==="visualizar"}>
                        <div className="box mt-3 mb-1">
                            <PettButton caption="Incluir Item" icone="plus" click={() => setItem({})}/>
                        </div>
                        <PettGrid className="mt-2" listagem={checklist.ITENS ?? []} rowSelect={(linha) => setItem(linha)}>
                            <PettColumn field="CKI_CODIGO" header="Código" align="right" alignHeader="right"></PettColumn>
                            <PettColumn field="CKI_DESCRICAO" header="Descrição"></PettColumn>
                            <PettColumn field="CKI_STATUS" header="Status" body={(rowData) => textoStatus(rowData.CKI_STATUS)} align="center" alignHeader="center"></PettColumn>
                        </PettGrid>
                    </PettIf>
                    <PettIf condicional={operacao==="inserir" || operacao==="atualizar"}>
                        <div className="box mt-3">
                            <span className="ms-2">Salve o checklist para incluir ou alterar os itens.</span>
                        </div>
                    </PettIf>
                </PettIf>
            </ColunaCentral>
        </PettIf>

        <PettIf condicional={operacao==="listar" || operacao===""}>
            <ColunaCentral left="false" right="false" className="container-fluid pt-3">
                <div className="row mb-3 g-1">
                    <PettFieldText size="col-lg-2 col-md-2 col-sm-12" label="CÓDIGO" name="CHK_CODIGO" value={pesquisa.CHK_CODIGO} set={setPesquisa} keyfilter="int"/>
                    <PettFieldText size="col-lg-4 col-md-4 col-sm-12" label="DESCRIÇÃO" name="CHK_DESCRICAO" value={pesquisa.CHK_DESCRICAO} set={setPesquisa}/>
                    <PettFieldDrop size="col-lg-2 col-md-3 col-sm-12" label="STATUS" name="CHK_STATUS" value={pesquisa.CHK_STATUS} set={setPesquisa} options={statusPesquisa}/>
                </div>

                <div className="box shadow-sm">
                    <PettButton caption="Pesquisar" icone="search" click={hPesquisar} />
                    <PettButton caption="Limpar" icone="reset" click={reset} />
                </div>

                <PettGrid className="my-4" listagem={listagem} rowSelect={onRowSelect}>
                    <PettColumn field="CHK_CODIGO" header="Código" sortable></PettColumn>
                    <PettColumn field="CHK_DESCRICAO" header="Descrição" sortable></PettColumn>
                    <PettColumn field="ITENS" header="Itens" body={(rowData) => Array.isArray(rowData.ITENS) ? rowData.ITENS.length : rowData.ITENS} sortable align="right" alignHeader="right"></PettColumn>
                    <PettColumn field="CHK_STATUS" header="Status" body={(rowData) => textoStatus(rowData.CHK_STATUS)} sortable align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="CHK_DTATUALIZACAO" header="Dt. Atualização" body={(rowData) => formatarDataStr2(rowData,'CHK_DTATUALIZACAO')} sortable align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="CHK_USUARIO" header="Atualizado Por" sortable></PettColumn>
                </PettGrid>
                <Sentinela onIntersect={() => carregarMais(operacao, pesquisa)} carregando={carregando} final={final} length={listagem.length} erro={erro} />
            </ColunaCentral>
        </PettIf>

        <ChecklistsItens showModal={item!==null} onCloseModal={fecharItem} checklist={checklist} item={item}/>
        <Rodape />
    </>
}

export default Checklists;
