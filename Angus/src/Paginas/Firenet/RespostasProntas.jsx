//Atualizacoes:
//2026.12.03 - Criada: cadastro das respostas prontas do atendimento pelo WhatsApp (rota firenet/zaprespostas do Phill), disponiveis
//             para todos os usuarios. No atendimento, a vendedora digita /atalho no campo da mensagem ou usa o botao do raio.
//2026.12.04 - Voltar vai para a rota /atendimentos (era /atendimento).
//2026.12.17 - Abre com a ultima pesquisa do usuario e grava a pesquisa ao pesquisar e ao limpar (usePesquisaSalva, tabela SQLS).
import { useContext, useEffect } from 'react';

import { PettButton } from 'pett-componentes';
import { PettColumn } from 'pett-componentes';
import { PettFieldDrop } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettFieldTextArea } from 'pett-componentes';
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
import { selectAtivoInativo } from '../../Combox';
import { formatarAtivoInativo, formatarDataStr, formatarDataStr2 } from '../../Funcoes';

const pesquisaVazia = { ZAR_CODIGO: '', ZAR_ATALHO: '', ZAR_TITULO: '', ZAR_STATUS: '' };
const statusPesquisa = [{ value: '', label: 'TODOS' }, ...selectAtivoInativo];

const vazio = {
    ZAR_CODIGO: '',
    ZAR_DTCADASTRO: '',
    ZAR_ATALHO: '',
    ZAR_TITULO: '',
    ZAR_STATUS: 'A',
    ZAR_TEXTO: '',
};

const transformarDados = (dados) => ({
    ZAR_CODIGO: dados.ZAR_CODIGO || '',
    ZAR_ATALHO: dados.ZAR_ATALHO || '',
    ZAR_TITULO: dados.ZAR_TITULO || '',
    ZAR_STATUS: dados.ZAR_STATUS || 'A',
    ZAR_TEXTO: dados.ZAR_TEXTO || '',
});

function RespostasProntas() {
    const { logout } = useContext(AuthContext);
    const { listagem, setListagem, carregando, carregarMais, final, listar, erro } = useListagem('firenet/zaprespostas', 'Respostas prontas listar', logout);
    const { pesquisa, setPesquisa, carregarPesquisa, gravarPesquisa } = usePesquisaSalva('RespostasProntas', pesquisaVazia);

    const {
        cancelarEdicao,
        cancelarInsercao,
        carregandoRegistro,
        disableFields,
        editar,
        excluir,
        inserir,
        operacao,
        registro: resposta,
        salvar,
        setOperacao,
        setRegistro: setResposta,
        visualizar,
    } = useTabela('firenet/zaprespostas', vazio, 'ZAR_CODIGO', 'ZAR_TITULO', transformarDados);

    const hSalvar    = () => salvar(listagem, setListagem);
    const hExcluir   = () => excluir(resposta, () => listar(pesquisa, true));
    const hEditar    = () => editar(resposta);
    const hListagem  = () => setOperacao('listar');
    const hPesquisar = () => { setOperacao('listar'); gravarPesquisa(pesquisa); listar(pesquisa, true); }

    useEffect(() => {
        listar(carregarPesquisa(), true);
        //eslint-disable-next-line
    },[]);

    function reset() {
        setPesquisa(pesquisaVazia);
        gravarPesquisa(pesquisaVazia);
        listar(pesquisaVazia, true);
    };

    return <>
        <BarraSuperior />
        <BarraOpcoes titulo="Respostas Prontas do WhatsApp" linkBack="/atendimentos">
            <PettButton caption="Localizar" icone="search"    click={hListagem}        condicional={operacao==="visualizar"}/>
            <PettButton caption="Novo"      icone="plus"      click={inserir}          condicional={operacao==="visualizar" || operacao==="listar"}/>
            <PettButton caption="Excluir"   icone="minus"     click={hExcluir}         condicional={operacao==="visualizar"}/>
            <PettButton caption="Editar"    icone="pencil"    click={hEditar}          condicional={operacao==="visualizar"}/>
            <PettButton caption="Salvar"    icone="checkmark" click={hSalvar}          condicional={operacao==="inserir" || operacao==="atualizar"}/>
            <PettButton caption="Cancelar"  icone="cancel"    click={cancelarInsercao} condicional={operacao==="inserir"}/>
            <PettButton caption="Cancelar"  icone="cancel"    click={cancelarEdicao}   condicional={operacao==="atualizar"}/>
            <AtualizadoPor usuario={resposta.ZAR_USUARIO} data={resposta.ZAR_DTATUALIZACAO} hora={resposta.ZAR_HRATUALIZACAO} condicional={operacao==="visualizar"}/>
        </BarraOpcoes>

        <PettIf condicional={operacao==="inserir" || operacao==="atualizar" || operacao==="visualizar"}>
            <ColunaCentral left="false" right="false" className="container-fluid pt-3">
                <Loading status={carregandoRegistro}/>
                <PettIf condicional={!carregandoRegistro}>
                    <div className="row g-1 mb-1">
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-4" label="CÓDIGO" name="ZAR_CODIGO" value={resposta.ZAR_CODIGO} readOnly disabled/>
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-4" label="DATA CADASTRO" name="ZAR_DTCADASTRO" value={formatarDataStr(resposta.ZAR_DTCADASTRO)} readOnly disabled/>
                        <PettFieldDrop size="col-lg-2 col-md-3 col-sm-4" label="STATUS" name="ZAR_STATUS" value={resposta.ZAR_STATUS} set={setResposta} options={selectAtivoInativo} readOnly={disableFields} disabled={disableFields}/>
                    </div>
                    <div className="row g-1 mb-1">
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-12" label="ATALHO (SEM A /)" name="ZAR_ATALHO" value={resposta.ZAR_ATALHO} set={setResposta} length="15" upper={false} readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldText size="col-lg-6 col-md-9 col-sm-12" label="TÍTULO" name="ZAR_TITULO" value={resposta.ZAR_TITULO} set={setResposta} length="50" upper={false} readOnly={disableFields} disabled={disableFields}/>
                    </div>
                    <div className="row g-1 mb-1">
                        <PettFieldTextArea size="col-lg-8 col-12" label="TEXTO" name="ZAR_TEXTO" value={resposta.ZAR_TEXTO ?? ''} set={setResposta} rows={10} upper={false} readOnly={disableFields} disabled={disableFields}/>
                    </div>
                    <div className="small">
                        Atalho: letras minúsculas sem acento, números, _ e -, até 15 caracteres. No atendimento, digite <b>/atalho</b> no campo da mensagem.<br/>
                        Variáveis trocadas ao inserir a resposta: <b>{'{saudacao}'}</b> (Bom dia/Boa tarde/Boa noite), <b>{'{nome}'}</b> e <b>{'{primeiro_nome}'}</b> (do cliente ou do contato), <b>{'{vendedor}'}</b> e <b>{'{empresa}'}</b>.
                    </div>
                </PettIf>
            </ColunaCentral>
        </PettIf>

        <PettIf condicional={operacao==="listar" || operacao===""}>
            <ColunaCentral left="false" right="false" className="container-fluid pt-3">
                <div className="row mb-2 g-1">
                    <PettFieldText size="col-lg-1 col-md-2 col-sm-12" label="CÓDIGO" name="ZAR_CODIGO" value={pesquisa.ZAR_CODIGO} set={setPesquisa} keyfilter="int"/>
                    <PettFieldText size="col-lg-2 col-md-3 col-sm-12" label="ATALHO" name="ZAR_ATALHO" value={pesquisa.ZAR_ATALHO} set={setPesquisa} upper={false}/>
                    <PettFieldText size="col-lg-4 col-md-4 col-sm-12" label="TÍTULO" name="ZAR_TITULO" value={pesquisa.ZAR_TITULO} set={setPesquisa}/>
                    <PettFieldDrop size="col-lg-2 col-md-3 col-sm-12" label="STATUS" name="ZAR_STATUS" value={pesquisa.ZAR_STATUS} set={setPesquisa} options={statusPesquisa}/>
                </div>

                <div className="box shadow-sm">
                    <PettButton caption="Pesquisar" icone="search" click={hPesquisar} />
                    <PettButton caption="Limpar" icone="reset" click={reset} />
                </div>

                <PettGrid className="my-4" listagem={listagem} rowSelect={(event) => visualizar(event.ZAR_CODIGO)}>
                    <PettColumn field="ZAR_CODIGO" header="Código" sortable></PettColumn>
                    <PettColumn field="ZAR_ATALHO" header="Atalho" body={(rowData) => '/' + rowData.ZAR_ATALHO} sortable></PettColumn>
                    <PettColumn field="ZAR_TITULO" header="Título" sortable></PettColumn>
                    <PettColumn field="ZAR_STATUS" header="Status" body={(rowData) => formatarAtivoInativo(rowData,'ZAR_STATUS')} sortable align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="ZAR_DTATUALIZACAO" header="Dt. Atualização" body={(rowData) => formatarDataStr2(rowData,'ZAR_DTATUALIZACAO')} sortable align="center" alignHeader="center"></PettColumn>
                </PettGrid>
                <Sentinela onIntersect={() => carregarMais(operacao, pesquisa)} carregando={carregando} final={final} length={listagem.length} erro={erro} />
            </ColunaCentral>
        </PettIf>
        <Rodape />
    </>
}

export default RespostasProntas;
