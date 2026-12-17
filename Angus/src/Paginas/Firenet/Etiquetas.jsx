//Atualizacoes:
//2026.11.30 - Criada a partir do FormEtiquetas do Firenet (rota firenet/etiquetas do Phill): comandos da impressora de etiquetas.
//2026.12.15 - Botao Imprimir (ImprimirEtiqueta1Click do Firenet): o ETQ_CONTEUDO vai pelo Rocker direto para a porta da impressora de
//             etiquetas configurada nele (o Firenet gravava um .txt e o PRINT.BAT fazia TYPE arquivo > porta).
//2026.12.17 - Abre com a ultima pesquisa do usuario e grava a pesquisa ao pesquisar e ao limpar (usePesquisaSalva, tabela SQLS).
import { useContext, useEffect } from 'react';

import { PettButton } from 'pett-componentes';
import { PettColumn } from 'pett-componentes';
import { PettFieldDrop } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettFieldTextArea } from 'pett-componentes';
import { PettGrid } from 'pett-componentes';
import { PettIf } from 'pett-componentes';
import { PettMensagem } from 'pett-componentes';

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
import { selectAtivoInativo } from '../../Combox';
import { formatarDataStr, formatarDataStr2 } from '../../Funcoes';
import { imprimirBrutoRocker, rockerAtivo } from '../../Rocker';

const statusPesquisa = [{ value: '', label: 'TODOS' }, ...selectAtivoInativo];

const pesquisaVazia = { ETQ_CODIGO: '', ETQ_DESCRICAO: '', ETQ_STATUS: '' };

// padroes do AfterInsert da TBEtiquetas do Firenet.
const vazio = { ETQ_CODIGO: '', ETQ_DESCRICAO: '', ETQ_STATUS: 'A', ETQ_CONTEUDO: '', ETQ_DTCADASTRO: '' };

// Campos enviados ao salvar.
const transformarDados = (dados) => ({
    ETQ_CODIGO: dados.ETQ_CODIGO || '',
    ETQ_DESCRICAO: dados.ETQ_DESCRICAO || '',
    ETQ_STATUS: dados.ETQ_STATUS || '',
    ETQ_CONTEUDO: dados.ETQ_CONTEUDO || '',
});

const textoStatus = (rowData) => rowData.ETQ_STATUS==='I' ? 'INATIVO' : 'ATIVO';

function Etiquetas() {
    const { logout } = useContext(AuthContext);
    const { listagem, setListagem, carregando, carregarMais, final, listar, erro } = useListagem('firenet/etiquetas', 'Etiquetas listar', logout);
    const { pesquisa, setPesquisa, carregarPesquisa, gravarPesquisa } = usePesquisaSalva('Etiquetas', pesquisaVazia);

    const {
        cancelarEdicao,
        cancelarInsercao,
        carregandoRegistro,
        disableFields,
        editar,
        excluir,
        inserir,
        operacao,
        registro: etiqueta,
        salvar,
        setOperacao,
        setRegistro: setEtiqueta,
        visualizar,
    } = useTabela('firenet/etiquetas', vazio, 'ETQ_CODIGO', 'ETQ_DESCRICAO', transformarDados);

    // Handlers que chamam os métodos do Hook passando contexto local
    const hSalvar    = () => salvar(listagem, setListagem);
    const hExcluir   = () => excluir(etiqueta, () => listar(pesquisa, true));
    const hEditar    = () => editar(etiqueta);
    const hListagem  = () => setOperacao('listar');
    const hPesquisar = () => { setOperacao('listar'); gravarPesquisa(pesquisa); listar(pesquisa, true); }

    useEffect(() => {
        listar(carregarPesquisa(), true);
    },[]);

    // ImprimirEtiqueta1Click: o conteudo gravado vai direto para a impressora de etiquetas pelo Rocker.
    async function imprimir() {
        if (!String(etiqueta.ETQ_CONTEUDO ?? '').trim()) { PettMensagem.aviso('Ooops!', 'A etiqueta não tem conteúdo.'); return; }
        if (!await PettMensagem.confirmar('Imprimir', 'Deseja imprimir a etiqueta ' + etiqueta.ETQ_DESCRICAO + '?')) return;
        if (!await rockerAtivo()) {
            PettMensagem.erro('Impressora local', 'O Rocker não está rodando nesta máquina. Abra o Rocker (agente de impressão) e configure a porta das etiquetas.');
            return;
        }
        PettMensagem.carregando('Processando...', 'Imprimindo a etiqueta...');
        try {
            await imprimirBrutoRocker(etiqueta.ETQ_CONTEUDO);
            PettMensagem.fechar();
            PettMensagem.sucesso('Yessss!', 'Etiqueta enviada para a impressora.');
        } catch (error) {
            PettMensagem.fechar();
            PettMensagem.erro('Impressora local', error?.message || 'O Rocker não respondeu.');
        }
    }

    function reset() {
        setPesquisa(pesquisaVazia);
        gravarPesquisa(pesquisaVazia);
        listar(pesquisaVazia, true);
    };

    const onRowSelect = (event) => {
        visualizar(event.ETQ_CODIGO);
    };

    return <>
        <BarraSuperior />
        <BarraOpcoes titulo="Etiquetas - Configuração" linkBack="/">
            <PettButton caption="Localizar" icone="search"    click={hListagem}        condicional={operacao==="visualizar"}/>
            <PettButton caption="Novo"      icone="plus"      click={inserir}          condicional={operacao==="visualizar" || operacao==="listar"}/>
            <PettButton caption="Excluir"   icone="minus"     click={hExcluir}         condicional={operacao==="visualizar"}/>
            <PettButton caption="Editar"    icone="pencil"    click={hEditar}          condicional={operacao==="visualizar"}/>
            <PettButton caption="Imprimir"  icone="print"     click={() => imprimir()} condicional={operacao==="visualizar"}/>
            <PettButton caption="Salvar"    icone="checkmark" click={hSalvar}          condicional={operacao==="inserir" || operacao==="atualizar"}/>
            <PettButton caption="Cancelar"  icone="cancel"    click={cancelarInsercao} condicional={operacao==="inserir"}/>
            <PettButton caption="Cancelar"  icone="cancel"    click={cancelarEdicao}   condicional={operacao==="atualizar"}/>
            <AtualizadoPor usuario={etiqueta.ETQ_USUARIO} data={etiqueta.ETQ_DTATUALIZACAO} hora={etiqueta.ETQ_HRATUALIZACAO} condicional={operacao==="visualizar"}/>
        </BarraOpcoes>

        <PettIf condicional={operacao==="inserir" || operacao==="atualizar" || operacao==="visualizar"}>
            <ColunaCentral left="false" right="false" className="container-fluid pt-3">
                <Loading status={carregandoRegistro}/>
                <PettIf condicional={!carregandoRegistro}>
                    <div className="row g-1">
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="CÓDIGO" name="ETQ_CODIGO" value={etiqueta.ETQ_CODIGO} readOnly disabled/>
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="DATA CADASTRO" name="ETQ_DTCADASTRO" value={formatarDataStr(etiqueta.ETQ_DTCADASTRO)} readOnly disabled/>
                        <PettFieldText size="col-lg-6 col-md-6 col-sm-12" label="DESCRIÇÃO" name="ETQ_DESCRICAO" value={etiqueta.ETQ_DESCRICAO} set={setEtiqueta} length="50" upper readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldDrop size="col-lg-2 col-md-3 col-sm-6" label="STATUS" name="ETQ_STATUS" value={etiqueta.ETQ_STATUS} set={setEtiqueta} options={selectAtivoInativo} readOnly={disableFields} disabled={disableFields}/>
                        {/* comandos da impressora (PPLA/PPLB/EPL...): fonte fixa e sem quebrar as linhas */}
                        <PettFieldTextArea size="col-12" label="CONTEÚDO" name="ETQ_CONTEUDO" value={etiqueta.ETQ_CONTEUDO} set={setEtiqueta} rows={20} font="font-monospace" quebrarLinha={false} readOnly={disableFields} disabled={disableFields}/>
                    </div>
                </PettIf>
            </ColunaCentral>
        </PettIf>

        <PettIf condicional={operacao==="listar" || operacao===""}>
            <ColunaCentral left="false" right="false" className="container-fluid pt-3">
                <div className="row mb-2 g-1">
                    <PettFieldText size="col-lg-2 col-md-2 col-sm-12" label="CÓDIGO" name="ETQ_CODIGO" value={pesquisa.ETQ_CODIGO} set={setPesquisa} keyfilter="int"/>
                    <PettFieldText size="col-lg-4 col-md-4 col-sm-12" label="DESCRIÇÃO" name="ETQ_DESCRICAO" value={pesquisa.ETQ_DESCRICAO} set={setPesquisa}/>
                    <PettFieldDrop size="col-lg-2 col-md-3 col-sm-12" label="STATUS" name="ETQ_STATUS" value={pesquisa.ETQ_STATUS} set={setPesquisa} options={statusPesquisa}/>
                </div>

                <div className="box shadow-sm">
                    <PettButton caption="Pesquisar" icone="search" click={hPesquisar} />
                    <PettButton caption="Limpar" icone="reset" click={reset} />
                </div>

                <PettGrid className="mt-4" listagem={listagem} rowSelect={onRowSelect}>
                    <PettColumn field="ETQ_CODIGO" header="Código" sortable></PettColumn>
                    <PettColumn field="ETQ_DESCRICAO" header="Descrição" sortable></PettColumn>
                    <PettColumn field="ETQ_STATUS" header="Status" body={textoStatus} sortable align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="ETQ_DTATUALIZACAO" header="Dt. Atualização" body={(rowData) => formatarDataStr2(rowData,'ETQ_DTATUALIZACAO')} sortable align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="ETQ_USUARIO" header="Atualizado Por" sortable></PettColumn>
                </PettGrid>
                <Sentinela onIntersect={() => carregarMais(operacao, pesquisa)} carregando={carregando} final={final} length={listagem.length} erro={erro} />
            </ColunaCentral>
        </PettIf>
        <Rodape />
    </>
}

export default Etiquetas;
