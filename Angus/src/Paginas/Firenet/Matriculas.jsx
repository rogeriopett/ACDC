//Atualizacoes:
//2026.12.16 - Criada a partir do FormMatriculas do Firenet (rota firenet/matriculas do Phill, modulo Escolar): cadastro, baixar,
//             cancelar, desistencia (com o motivo), reabrir, pre-matricula, transferir o aluno para outra turma e tipo de pagamento.
//2026.12.16 - Botao Relatorios (MatriculasRel, os relatorios do MatriculasRel do Firenet).
//2026.12.17 - Abre com a ultima pesquisa do usuario e grava a pesquisa ao pesquisar e ao limpar (usePesquisaSalva, tabela SQLS).
import { useContext, useEffect, useState } from 'react';

import { PettBadge } from 'pett-componentes';
import { PettButton } from 'pett-componentes';
import { PettColumn } from 'pett-componentes';
import { PettFieldDate } from 'pett-componentes';
import { PettFieldDrop } from 'pett-componentes';
import { PettFieldLoc } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettFieldTextArea } from 'pett-componentes';
import { PettGrid } from 'pett-componentes';
import { PettIf } from 'pett-componentes';
import { PettMensagem } from 'pett-componentes';
import { PettModal } from 'pett-componentes';

import Api from '../../Api';
import { AuthContext } from '../../Contextos/Auth';
import { useListagem } from '../../Hooks/useListagem';
import { usePesquisaSalva } from '../../Hooks/usePesquisaSalva';
import { useLocalizar, CLIENTES, MOTIVOS, TURMAS, VENDEDORES } from '../../Hooks/useLocalizar';
import { useTabela } from '../../Hooks/useTabela';
import AtualizadoPor from '../../Componentes/AtualizadoPor';
import BarraOpcoes from '../../Componentes/BarraOpcoes';
import BarraSuperior from '../../Componentes/BarraSuperior';
import ClientesLoc from '../../Componentes/Localizadores/ClientesLoc';
import ColunaCentral from '../../Componentes/ColunaCentral';
import Loading from '../../Componentes/Loading';
import MatriculasRel from './MatriculasRel';
import MotivosLoc from '../../Componentes/Localizadores/MotivosLoc';
import Rodape from '../../Componentes/Rodape';
import Sentinela from '../../Componentes/Sentinela';
import TurmasLoc from '../../Componentes/Localizadores/TurmasLoc';
import VendedoresLoc from '../../Componentes/Localizadores/VendedoresLoc';
import { selectSimNaoIndefinido, selectStatusMatricula, selectTipoAluno, selectTipoMatricula } from '../../Combox';
import { formatarDataStr, formatarDataStr2, tratarCatch } from '../../Funcoes';

const mapaClientes   = { MAT_CLIENTE: 'CLI_CODIGO', CLI_NOME: 'CLI_NOME' };
const mapaTurmas     = { MAT_TURMA: 'TUR_CODIGO', TUR_DESCRICAO: 'TUR_DESCRICAO' };
const mapaVendedores = { MAT_VENDEDOR: 'VEN_CODIGO', VEN_NOME: 'VEN_NOME' };
const mapaMotivos    = { MAT_DESISTENCIA: 'MOT_CODIGO', MOT_DESCRICAO: 'MOT_DESCRICAO' };

const statusPesquisa = [{ value: '', label: 'TODAS' }, ...selectStatusMatricula];

// cor do badge de cada status.
const coresStatus = { A: 'green', B: 'blue', C: 'red', D: 'orange', P: 'neutral', T: 'neutral' };

const pesquisaVazia = { MAT_CODIGO: '', CLI_NOME: '', TUR_DESCRICAO: '', VEN_NOME: '', MAT_STATUS: 'A', DATAINICIAL: '', DATAFINAL: '' };

// padroes do AfterInsert da TBMatriculas do Firenet.
const vazio = {
    MAT_CODIGO: '',
    MAT_DTCADASTRO: '',
    MAT_CLIENTE: '',
    CLI_NOME: '',
    MAT_TURMA: '',
    TUR_DESCRICAO: '',
    MAT_VENDEDOR: '',
    VEN_NOME: '',
    MAT_STATUS: 'A',
    MAT_APROVADO: 'I',
    MAT_CONTABILIZAR: 'I',
    MAT_TIPO: 'A',
    MAT_TIPOMATRICULA: 'M',
    MAT_VENDA: '',
    MAT_VENDAMATERIAL: '',
    MAT_DESISTENCIA: '',
    MOT_DESCRICAO: '',
    MAT_MEDIAFINAL: '',
    MAT_MEDIAEXERCICIOS: '',
    MAT_CONCEITOEXERCICIOS: '',
    MAT_CONCEITOGERAL: '',
    MAT_CONCEITODISCURSO: '',
    MAT_CONCEITOLITERATURA: '',
    MAT_OBSERVACOES: '',
};

// Campos enviados ao salvar (status, medias, conceito dos exercicios e tipo de pagamento tem rotinas proprias).
const transformarDados = (dados) => ({
    MAT_CODIGO: dados.MAT_CODIGO || '',
    MAT_CLIENTE: dados.MAT_CLIENTE || '',
    MAT_TURMA: dados.MAT_TURMA || '',
    MAT_VENDEDOR: dados.MAT_VENDEDOR || '',
    MAT_APROVADO: dados.MAT_APROVADO || 'I',
    MAT_TIPO: dados.MAT_TIPO || 'A',
    MAT_TIPOMATRICULA: dados.MAT_TIPOMATRICULA || 'M',
    MAT_VENDA: dados.MAT_VENDA || '',
    MAT_VENDAMATERIAL: dados.MAT_VENDAMATERIAL || '',
    MAT_DESISTENCIA: dados.MAT_DESISTENCIA || '',
    MAT_CONCEITOGERAL: dados.MAT_CONCEITOGERAL || '',
    MAT_CONCEITODISCURSO: dados.MAT_CONCEITODISCURSO || '',
    MAT_CONCEITOLITERATURA: dados.MAT_CONCEITOLITERATURA || '',
    MAT_OBSERVACOES: dados.MAT_OBSERVACOES || '',
});

const badgeStatus = (rowData) => (
    <PettBadge variant={coresStatus[rowData.MAT_STATUS] ?? 'neutral'} contador={false}>
        {selectStatusMatricula.find((s) => s.value===rowData.MAT_STATUS)?.label ?? rowData.MAT_STATUS}
    </PettBadge>
);

function Matriculas() {
    const { logout, empresaSelecionada } = useContext(AuthContext);
    const { localizar, selecionar } = useLocalizar();
    const { listagem, setListagem, carregando, carregarMais, final, listar, erro } = useListagem('firenet/matriculas', 'Matriculas listar', logout);
    const { pesquisa, setPesquisa, carregarPesquisa, gravarPesquisa } = usePesquisaSalva('Matriculas', pesquisaVazia);
    const [ showClientesLoc, setShowClientesLoc ] = useState(false);
    const [ showVendedoresLoc, setShowVendedoresLoc ] = useState(false);
    const [ showMotivosLoc, setShowMotivosLoc ] = useState(false);
    // a quem o localizador de turmas atende: 'cadastro' (campo TURMA) ou 'transferir'.
    const [ turmasLoc, setTurmasLoc ] = useState('');
    const [ showDesistencia, setShowDesistencia ] = useState(false);
    const [ showRel, setShowRel ] = useState(false);
    const [ desistencia, setDesistencia ] = useState({ MAT_DESISTENCIA: '', MOT_DESCRICAO: '' });

    const {
        cancelarEdicao,
        cancelarInsercao,
        carregandoRegistro,
        disableFields,
        editar,
        excluir,
        inserir,
        operacao,
        registro: matricula,
        salvar,
        setOperacao,
        setRegistro: setMatricula,
        visualizar,
    } = useTabela('firenet/matriculas', vazio, 'MAT_CODIGO', 'CLI_NOME', transformarDados);

    const aberta = matricula.MAT_STATUS === 'A';

    // Handlers que chamam os métodos do Hook passando contexto local
    const hSalvar    = () => salvar(listagem, setListagem);
    const hExcluir   = () => excluir(matricula, () => listar(pesquisa, true));
    const hEditar    = () => editar(matricula);
    const hNovo      = () => inserir();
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
        visualizar(event.MAT_CODIGO);
    };

    // ops da matricula que devolvem a matricula (a do transferir e a nova); o aviso aparece numa mensagem.
    async function executar(op, campos = {}) {
        const formData = new FormData();
        formData.set('op', op);
        formData.set('empresa', empresaSelecionada.value);
        formData.set('MAT_CODIGO', matricula.MAT_CODIGO);
        Object.keys(campos).forEach((key) => formData.set(key, campos[key] ?? ''));
        try {
            PettMensagem.carregando('Processando...', 'Aguarde...');
            const response = await Api.post('firenet/matriculas', formData);
            PettMensagem.fechar();
            if (response.data.erro === 'S') throw response;
            const nova = response.data.msg;
            setMatricula(nova);
            if (nova.MAT_CODIGO === matricula.MAT_CODIGO)
                setListagem(prev => prev.map(item => item.MAT_CODIGO === nova.MAT_CODIGO ? { ...item, ...nova } : item));
            else
                listar(pesquisa, true);
            if (response.data.aviso) PettMensagem.sucesso('Matrícula', response.data.aviso);
            return true;
        } catch (error) {
            PettMensagem.fechar();
            tratarCatch('Matriculas '+op, error, logout);
            return false;
        }
    }

    async function confirmarStatus(op, titulo, texto) {
        if (await PettMensagem.confirmar(titulo, texto)) executar(op);
    }

    function abrirDesistencia() {
        setDesistencia({ MAT_DESISTENCIA: matricula.MAT_DESISTENCIA ?? '', MOT_DESCRICAO: matricula.MOT_DESCRICAO ?? '' });
        setShowDesistencia(true);
    }

    async function efetuarDesistencia() {
        if (await executar('desistencia', { MAT_DESISTENCIA: desistencia.MAT_DESISTENCIA })) setShowDesistencia(false);
    }

    async function convenio(valor) {
        const rotulo = selectSimNaoIndefinido.find((s) => s.value===valor)?.label;
        if (await PettMensagem.confirmar('Tipo de pagamento', `Alterar o tipo de pagamento (convênio) para ${rotulo}?`))
            executar('convenio', { MAT_CONTABILIZAR: valor });
    }

    async function turmasLocClose(data) {
        const destino = turmasLoc;
        setTurmasLoc('');
        if (destino === 'cadastro') { selecionar(data, setMatricula, mapaTurmas); return; }
        if (data.LOC !== true) return;
        if (data.TUR_CODIGO === matricula.MAT_TURMA) { PettMensagem.aviso('Transferir', 'A turma selecionada é a mesma da matrícula.'); return; }
        if (await PettMensagem.confirmar('Transferir aluno', `Transferir o aluno para a turma ${data.TUR_DESCRICAO}? Uma nova matrícula será gerada, e esta ficará como transferida.`))
            executar('transferir', { TUR_CODIGO: data.TUR_CODIGO });
    }

    return <>
        <BarraSuperior />
        <BarraOpcoes titulo="Cadastro de Matrículas" linkBack="/">
            <PettButton caption="Localizar"  icone="search"    click={hListagem}        condicional={operacao==="visualizar"}/>
            <PettButton caption="Novo"       icone="plus"      click={hNovo}            condicional={operacao==="visualizar" || operacao==="listar"}/>
            <PettButton caption="Excluir"    icone="minus"     click={hExcluir}         condicional={operacao==="visualizar"}/>
            <PettButton caption="Editar"     icone="pencil"    click={hEditar}          condicional={operacao==="visualizar"}/>
            <PettButton caption="Opções"     icone="opened_folder"    condicional={operacao==="visualizar"} menu={[
                { rotulo: 'Baixar matrícula', disabled: !aberta, onClick: () => confirmarStatus('baixar', 'Baixar matrícula', 'Efetuar a baixa da matrícula? O aluno fica aprovado se a média final alcançar a média mínima da turma.') },
                { rotulo: 'Cancelar matrícula', disabled: !aberta, onClick: () => confirmarStatus('cancelar', 'Cancelar matrícula', 'Efetuar o cancelamento da matrícula?') },
                { rotulo: 'Efetuar desistência', disabled: !aberta, onClick: abrirDesistencia },
                { rotulo: 'Marcar como pré-matrícula', disabled: !aberta, onClick: () => confirmarStatus('prematricula', 'Pré-matrícula', 'Marcar como pré-matrícula?') },
                { rotulo: 'Reabrir matrícula', disabled: aberta, onClick: () => confirmarStatus('reabrir', 'Reabrir matrícula', 'Reabrir a matrícula?') },
                { divisor: true },
                { rotulo: 'Transferir aluno para outra turma', disabled: !aberta, onClick: () => setTurmasLoc('transferir') },
                { divisor: true },
                ...selectSimNaoIndefinido.map((s) => ({ rotulo: 'Tipo de pagamento: ' + s.label, disabled: matricula.MAT_CONTABILIZAR===s.value, onClick: () => convenio(s.value) })),
            ]}/>
            <PettButton caption="Relatórios" icone="print"     click={() => setShowRel(true)} condicional={operacao==="visualizar" || operacao==="listar"}/>
            <PettButton caption="Salvar"     icone="checkmark" click={hSalvar}         condicional={operacao==="inserir" || operacao==="atualizar"}/>
            <PettButton caption="Cancelar"   icone="cancel"    click={cancelarInsercao} condicional={operacao==="inserir"}/>
            <PettButton caption="Cancelar"   icone="cancel"    click={cancelarEdicao}   condicional={operacao==="atualizar"}/>
            <AtualizadoPor usuario={matricula.MAT_USUARIO} data={matricula.MAT_DTATUALIZACAO} hora={matricula.MAT_HRATUALIZACAO} condicional={operacao==="visualizar"}/>
        </BarraOpcoes>

        <PettIf condicional={operacao==="inserir" || operacao==="atualizar" || operacao==="visualizar"}>
            <ColunaCentral left="false" right="false" className="container-fluid pt-3">
                <Loading status={carregandoRegistro}/>
                <PettIf condicional={!carregandoRegistro}>
                    <div className="row g-1 mb-1">
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-4" label="CÓDIGO" name="MAT_CODIGO" value={matricula.MAT_CODIGO} readOnly disabled/>
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-4" label="DATA CADASTRO" name="MAT_DTCADASTRO" value={formatarDataStr(matricula.MAT_DTCADASTRO)} readOnly disabled/>
                        <PettFieldDrop size="col-lg-2 col-md-3 col-sm-4" label="STATUS" name="MAT_STATUS" value={matricula.MAT_STATUS} options={selectStatusMatricula} readOnly disabled/>
                        <PettFieldDrop size="col-lg-2 col-md-3 col-sm-4" label="TIPO MATRÍCULA" name="MAT_TIPOMATRICULA" value={matricula.MAT_TIPOMATRICULA} set={setMatricula} options={selectTipoMatricula} readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldDrop size="col-lg-2 col-md-3 col-sm-4" label="TIPO ALUNO" name="MAT_TIPO" value={matricula.MAT_TIPO} set={setMatricula} options={selectTipoAluno} readOnly={disableFields} disabled={disableFields}/>
                    </div>
                    <div className="row g-1 mb-1">
                        <PettFieldLoc size="col-lg-2 col-md-3 col-sm-4" label="CLIENTE" name="MAT_CLIENTE" value={matricula.MAT_CLIENTE} set={setMatricula} keyfilter="int" onClick={() => setShowClientesLoc(true)} onBlur={(e) => localizar(CLIENTES, e.target.value, setMatricula, mapaClientes)} readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldText size="col-lg-4 col-md-6 col-sm-8" label="NOME CLIENTE" name="CLI_NOME" value={matricula.CLI_NOME} readOnly disabled/>
                    </div>
                    <div className="row g-1 mb-1">
                        <PettFieldLoc size="col-lg-2 col-md-3 col-sm-4" label="TURMA" name="MAT_TURMA" value={matricula.MAT_TURMA} set={setMatricula} keyfilter="int" onClick={() => setTurmasLoc('cadastro')} onBlur={(e) => localizar(TURMAS, e.target.value, setMatricula, mapaTurmas)} readOnly={operacao!=="inserir"} disabled={operacao!=="inserir"}/>
                        <PettFieldText size="col-lg-4 col-md-6 col-sm-8" label="DESCRIÇÃO TURMA" name="TUR_DESCRICAO" value={matricula.TUR_DESCRICAO} readOnly disabled/>
                    </div>
                    <div className="row g-1 mb-1">
                        <PettFieldLoc size="col-lg-2 col-md-3 col-sm-4" label="VENDEDOR" name="MAT_VENDEDOR" value={matricula.MAT_VENDEDOR} set={setMatricula} keyfilter="int" onClick={() => setShowVendedoresLoc(true)} onBlur={(e) => localizar(VENDEDORES, e.target.value, setMatricula, mapaVendedores)} readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldText size="col-lg-4 col-md-6 col-sm-8" label="NOME VENDEDOR" name="VEN_NOME" value={matricula.VEN_NOME} readOnly disabled/>
                    </div>
                    <div className="row g-1 mb-1">
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="VENDA" name="MAT_VENDA" value={matricula.MAT_VENDA} set={setMatricula} keyfilter="int" readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="VENDA MATERIAL" name="MAT_VENDAMATERIAL" value={matricula.MAT_VENDAMATERIAL} set={setMatricula} keyfilter="int" readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldDrop size="col-lg-2 col-md-3 col-sm-6" label="CONVÊNIO" name="MAT_CONTABILIZAR" value={matricula.MAT_CONTABILIZAR} options={selectSimNaoIndefinido} readOnly disabled/>
                        <PettFieldDrop size="col-lg-2 col-md-3 col-sm-6" label="APROVADO" name="MAT_APROVADO" value={matricula.MAT_APROVADO} set={setMatricula} options={selectSimNaoIndefinido} readOnly={disableFields} disabled={disableFields}/>
                    </div>
                    <div className="row g-1 mb-1">
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="MÉDIA FINAL" name="MAT_MEDIAFINAL" value={matricula.MAT_MEDIAFINAL} readOnly disabled/>
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="MÉDIA EXERCÍCIOS" name="MAT_MEDIAEXERCICIOS" value={matricula.MAT_MEDIAEXERCICIOS} readOnly disabled/>
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="CONCEITO EXERCÍCIOS" name="MAT_CONCEITOEXERCICIOS" value={matricula.MAT_CONCEITOEXERCICIOS} readOnly disabled/>
                    </div>
                    <div className="row g-1 mb-1">
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-4" label="CONCEITO GERAL" name="MAT_CONCEITOGERAL" value={matricula.MAT_CONCEITOGERAL} set={setMatricula} length="2" upper readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-4" label="CONCEITO DISCURSO" name="MAT_CONCEITODISCURSO" value={matricula.MAT_CONCEITODISCURSO} set={setMatricula} length="2" upper readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-4" label="CONCEITO LITERATURA" name="MAT_CONCEITOLITERATURA" value={matricula.MAT_CONCEITOLITERATURA} set={setMatricula} length="2" upper readOnly={disableFields} disabled={disableFields}/>
                    </div>
                    <div className="row g-1 mb-1">
                        <PettFieldLoc size="col-lg-2 col-md-3 col-sm-4" label="MOTIVO DESISTÊNCIA" name="MAT_DESISTENCIA" value={matricula.MAT_DESISTENCIA} set={setMatricula} keyfilter="int" onClick={() => setShowMotivosLoc(true)} onBlur={(e) => localizar(MOTIVOS, e.target.value, setMatricula, mapaMotivos)} readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldText size="col-lg-4 col-md-6 col-sm-8" label="DESCRIÇÃO MOTIVO" name="MOT_DESCRICAO" value={matricula.MOT_DESCRICAO} readOnly disabled/>
                    </div>
                    <div className="row g-1 mb-1">
                        <PettFieldTextArea size="col-lg-8 col-12" label="OBSERVAÇÕES" name="MAT_OBSERVACOES" value={matricula.MAT_OBSERVACOES} set={setMatricula} rows="5" readOnly={disableFields} disabled={disableFields}/>
                    </div>
                </PettIf>
            </ColunaCentral>
        </PettIf>

        <PettIf condicional={operacao==="listar" || operacao===""}>
            <ColunaCentral left="false" right="false" className="container-fluid pt-3">
                <div className="row g-1 mb-3">
                    <PettFieldDate size="col-lg-2 col-md-3 col-sm-6" label="CADASTRO DE" name="DATAINICIAL" value={pesquisa.DATAINICIAL} set={setPesquisa}/>
                    <PettFieldDate size="col-lg-2 col-md-3 col-sm-6" label="ATÉ" name="DATAFINAL" value={pesquisa.DATAFINAL} set={setPesquisa}/>
                    <PettFieldText size="col-lg-1 col-md-2 col-sm-12" label="CÓDIGO" name="MAT_CODIGO" value={pesquisa.MAT_CODIGO} set={setPesquisa} keyfilter="int"/>
                    <PettFieldText size="col-lg-3 col-md-4 col-sm-12" label="ALUNO" name="CLI_NOME" value={pesquisa.CLI_NOME} set={setPesquisa}/>
                    <PettFieldText size="col-lg-3 col-md-4 col-sm-12" label="TURMA" name="TUR_DESCRICAO" value={pesquisa.TUR_DESCRICAO} set={setPesquisa}/>
                    <PettFieldText size="col-lg-2 col-md-4 col-sm-12" label="VENDEDOR" name="VEN_NOME" value={pesquisa.VEN_NOME} set={setPesquisa}/>
                    <PettFieldDrop size="col-lg-2 col-md-2 col-sm-12" label="STATUS" name="MAT_STATUS" value={pesquisa.MAT_STATUS} set={setPesquisa} options={statusPesquisa}/>
                </div>

                <div className="box shadow-sm">
                    <PettButton caption="Pesquisar" icone="search" click={hPesquisar} />
                    <PettButton caption="Limpar" icone="reset" click={reset} />
                </div>

                <PettGrid className="mt-4" listagem={listagem} rowSelect={onRowSelect}>
                    <PettColumn field="MAT_CODIGO" header="Código" sortable></PettColumn>
                    <PettColumn field="MAT_DTCADASTRO" header="Cadastro" body={(rowData) => formatarDataStr2(rowData,'MAT_DTCADASTRO')} sortable align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="CLI_NOME" header="Aluno" sortable></PettColumn>
                    <PettColumn field="TUR_DESCRICAO" header="Turma" sortable></PettColumn>
                    <PettColumn field="VEN_NOME" header="Vendedor" sortable></PettColumn>
                    <PettColumn field="MAT_STATUS" header="Status" body={badgeStatus} sortable align="center" alignHeader="center"></PettColumn>
                </PettGrid>
                <Sentinela onIntersect={() => carregarMais(operacao, pesquisa)} carregando={carregando} final={final} length={listagem.length} erro={erro} />
            </ColunaCentral>
        </PettIf>
        <Rodape />

        <ClientesLoc showModal={showClientesLoc} onCloseModal={(data) => { selecionar(data, setMatricula, mapaClientes); setShowClientesLoc(false); }}/>
        <VendedoresLoc showModal={showVendedoresLoc} onCloseModal={(data) => { selecionar(data, setMatricula, mapaVendedores); setShowVendedoresLoc(false); }}/>
        <TurmasLoc showModal={turmasLoc !== ''} onCloseModal={turmasLocClose}/>

        <PettModal show={showDesistencia} size="md" position="top" title="Efetuar desistência" onHide={() => setShowDesistencia(false)}>
            <div className="row g-1 mb-1">
                <PettFieldLoc size="col-4" label="MOTIVO" name="MAT_DESISTENCIA" value={desistencia.MAT_DESISTENCIA} set={setDesistencia} keyfilter="int" onClick={() => setShowMotivosLoc(true)} onBlur={(e) => localizar(MOTIVOS, e.target.value, setDesistencia, mapaMotivos)}/>
                <PettFieldText size="col-8" label="DESCRIÇÃO MOTIVO" name="MOT_DESCRICAO" value={desistencia.MOT_DESCRICAO} readOnly disabled/>
            </div>
            <PettModal.Footer>
                <PettButton caption="Confirmar" icone="checkmark" click={efetuarDesistencia}/>
                <PettButton caption="Cancelar" icone="cancel" click={() => setShowDesistencia(false)}/>
            </PettModal.Footer>
        </PettModal>

        <MotivosLoc showModal={showMotivosLoc} onCloseModal={(data) => {
            // o localizador atende o campo do cadastro e o modal da desistencia.
            selecionar(data, showDesistencia ? setDesistencia : setMatricula, mapaMotivos);
            setShowMotivosLoc(false);
        }}/>

        <MatriculasRel showModal={showRel} onCloseModal={() => setShowRel(false)}
            cliente={operacao==="visualizar" ? matricula.MAT_CLIENTE : ''} nomeCliente={matricula.CLI_NOME}
            turma={operacao==="visualizar" ? matricula.MAT_TURMA : ''} descricaoTurma={matricula.TUR_DESCRICAO}/>
    </>
}

export default Matriculas;
