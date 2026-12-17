//Atualizacoes:
//2026.11.30 - Criada a partir do FormCreditoPresumido do Firenet (rota firenet/creditopres do Phill): creditos presumidos da reforma tributaria.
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
import { useTabela } from '../../Hooks/useTabela';
import AtualizadoPor from '../../Componentes/AtualizadoPor';
import BarraOpcoes from '../../Componentes/BarraOpcoes';
import BarraSuperior from '../../Componentes/BarraSuperior';
import ColunaCentral from '../../Componentes/ColunaCentral';
import Loading from '../../Componentes/Loading';
import Rodape from '../../Componentes/Rodape';
import Sentinela from '../../Componentes/Sentinela';
import { selectSimNao } from '../../Combox';
import { formatarDataStr, formatarDataStr2 } from '../../Funcoes';

// campos S/N da tela, na ordem do FormCreditoPresumido.
const camposSN = [
    ['CPR_APROPRIADFE', 'APROPRIA DFE'], ['CPR_IBS', 'TRIBUTO IBS'], ['CPR_APROPRIAEVENTO', 'APROPRIA EVENTO'],
    ['CPR_CBS', 'TRIBUTO CBS'], ['CPR_DEDUZTOTAL', 'DEDUZ VALOR TOTAL'],
];

const pesquisaVazia = { CPR_CODIGO: '', CPR_DESCRICAO: '' };

// padroes do AfterInsert da TBCreditoPres do Firenet.
const vazio = { CPR_CODIGO: '', CPR_DESCRICAO: '', CPR_DTCADASTRO: '' };
camposSN.forEach(([campo]) => { vazio[campo] = 'S'; });

// Campos enviados ao salvar.
const transformarDados = (dados) => {
    const enviar = { CPR_CODIGO: dados.CPR_CODIGO ?? '', CPR_DESCRICAO: dados.CPR_DESCRICAO || '' };
    camposSN.forEach(([campo]) => { enviar[campo] = dados[campo] || ''; });
    return enviar;
};

function CreditoPresumido() {
    const { logout } = useContext(AuthContext);
    const { listagem, setListagem, carregando, carregarMais, final, listar, erro } = useListagem('firenet/creditopres', 'CreditoPresumido listar', logout);
    const { pesquisa, setPesquisa, carregarPesquisa, gravarPesquisa } = usePesquisaSalva('CreditoPresumido', pesquisaVazia);

    const {
        cancelarEdicao,
        cancelarInsercao,
        carregandoRegistro,
        disableFields,
        editar,
        excluir,
        inserir,
        operacao,
        registro: credito,
        salvar,
        setOperacao,
        setRegistro: setCredito,
        visualizar,
    } = useTabela('firenet/creditopres', vazio, 'CPR_CODIGO', 'CPR_DESCRICAO', transformarDados);

    // Handlers que chamam os métodos do Hook passando contexto local
    const hSalvar    = () => salvar(listagem, setListagem);
    const hExcluir   = () => excluir(credito, () => listar(pesquisa, true));
    const hEditar    = () => editar(credito);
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
        visualizar(event.CPR_CODIGO);
    };

    return <>
        <BarraSuperior />
        <BarraOpcoes titulo="Cadastro Crédito Presumido" linkBack="/">
            <PettButton caption="Localizar" icone="search"    click={hListagem}        condicional={operacao==="visualizar"}/>
            <PettButton caption="Novo"      icone="plus"      click={inserir}          condicional={operacao==="visualizar" || operacao==="listar"}/>
            <PettButton caption="Excluir"   icone="minus"     click={hExcluir}         condicional={operacao==="visualizar"}/>
            <PettButton caption="Editar"    icone="pencil"    click={hEditar}          condicional={operacao==="visualizar"}/>
            <PettButton caption="Salvar"    icone="checkmark" click={hSalvar}          condicional={operacao==="inserir" || operacao==="atualizar"}/>
            <PettButton caption="Cancelar"  icone="cancel"    click={cancelarInsercao} condicional={operacao==="inserir"}/>
            <PettButton caption="Cancelar"  icone="cancel"    click={cancelarEdicao}   condicional={operacao==="atualizar"}/>
            <AtualizadoPor usuario={credito.CPR_USUARIO} data={credito.CPR_DTATUALIZACAO} hora={credito.CPR_HRATUALIZACAO} condicional={operacao==="visualizar"}/>
        </BarraOpcoes>

        <PettIf condicional={operacao==="inserir" || operacao==="atualizar" || operacao==="visualizar"}>
            <ColunaCentral left="false" right="false" className="container-fluid pt-3">
                <Loading status={carregandoRegistro}/>
                <PettIf condicional={!carregandoRegistro}>
                    <div className="row g-1">
                        {/* o codigo e digitado na inclusao e nao muda depois */}
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="CÓDIGO" name="CPR_CODIGO" value={credito.CPR_CODIGO} set={setCredito} keyfilter="int" readOnly={operacao!=="inserir"} disabled={operacao!=="inserir"}/>
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="DATA CADASTRO" name="CPR_DTCADASTRO" value={formatarDataStr(credito.CPR_DTCADASTRO)} readOnly disabled/>
                        <PettFieldText size="col-lg-8 col-md-6 col-sm-12" label="DESCRIÇÃO" name="CPR_DESCRICAO" value={credito.CPR_DESCRICAO} set={setCredito} length="300" readOnly={disableFields} disabled={disableFields}/>
                        {camposSN.map(([campo, rotulo]) => <PettFieldDrop key={campo} size="col-lg-2 col-md-3 col-sm-4" label={rotulo} name={campo} value={credito[campo]} set={setCredito} options={selectSimNao} readOnly={disableFields} disabled={disableFields}/>)}
                    </div>
                </PettIf>
            </ColunaCentral>
        </PettIf>

        <PettIf condicional={operacao==="listar" || operacao===""}>
            <ColunaCentral left="false" right="false" className="container-fluid pt-3">
                <div className="row mb-2 g-1">
                    <PettFieldText size="col-lg-2 col-md-2 col-sm-12" label="CÓDIGO" name="CPR_CODIGO" value={pesquisa.CPR_CODIGO} set={setPesquisa} keyfilter="int"/>
                    <PettFieldText size="col-lg-4 col-md-4 col-sm-12" label="DESCRIÇÃO" name="CPR_DESCRICAO" value={pesquisa.CPR_DESCRICAO} set={setPesquisa}/>
                </div>

                <div className="box shadow-sm">
                    <PettButton caption="Pesquisar" icone="search" click={hPesquisar} />
                    <PettButton caption="Limpar" icone="reset" click={reset} />
                </div>

                <PettGrid className="mt-4" listagem={listagem} rowSelect={onRowSelect}>
                    <PettColumn field="CPR_CODIGO" header="Código" sortable></PettColumn>
                    <PettColumn field="CPR_DESCRICAO" header="Descrição" sortable></PettColumn>
                    <PettColumn field="CPR_DTATUALIZACAO" header="Dt. Atualização" body={(rowData) => formatarDataStr2(rowData,'CPR_DTATUALIZACAO')} sortable align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="CPR_USUARIO" header="Atualizado Por" sortable></PettColumn>
                </PettGrid>
                <Sentinela onIntersect={() => carregarMais(operacao, pesquisa)} carregando={carregando} final={final} length={listagem.length} erro={erro} />
            </ColunaCentral>
        </PettIf>
        <Rodape />
    </>
}

export default CreditoPresumido;
