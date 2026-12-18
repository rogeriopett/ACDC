//Atualizacoes:
//2026.12.18 - Criada a partir do FormEquipamentos do Firenet (rota firenet/equipamentos do Phill), com a pesquisa do
//             FormEquipamentosLoc e o Consultar Placa (op consultarplaca, API Brasil): preenche os campos do veiculo na edicao.
//2026.12.18 - Consultar Placa no modal EquipamentosPlaca, disponivel sempre; na inclusao/edicao, o Cadastrar Placa leva os dados.
//2026.12.18 - Pesquisa com o periodo do cadastro padrao no mes atual (primeiro e ultimo dia); o Limpar volta a ele.
import { useContext, useEffect, useState } from 'react';
import { useParams } from 'react-router-dom';

import { PettButton } from 'pett-componentes';
import { PettColumn } from 'pett-componentes';
import { PettFieldDate } from 'pett-componentes';
import { PettFieldDrop } from 'pett-componentes';
import { PettFieldLoc } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettFieldTextArea } from 'pett-componentes';
import { PettGrid } from 'pett-componentes';
import { PettIf } from 'pett-componentes';

import { AuthContext } from '../../Contextos/Auth';
import { useListagem } from '../../Hooks/useListagem';
import { useLocalizar, CLIENTES } from '../../Hooks/useLocalizar';
import { usePesquisaSalva } from '../../Hooks/usePesquisaSalva';
import { useTabela } from '../../Hooks/useTabela';
import AtualizadoPor from '../../Componentes/AtualizadoPor';
import BarraOpcoes from '../../Componentes/BarraOpcoes';
import BarraSuperior from '../../Componentes/BarraSuperior';
import ColunaCentral from '../../Componentes/ColunaCentral';
import Loading from '../../Componentes/Loading';
import Rodape from '../../Componentes/Rodape';
import Sentinela from '../../Componentes/Sentinela';
import ClientesLoc from '../../Componentes/Localizadores/ClientesLoc';
import EquipamentosPlaca from './EquipamentosPlaca';
import { selectAtivoInativo } from '../../Combox';
import { formatarDataFb, formatarDataStr, formatarDataStr2, primeiroDiaMes, ultimoDiaMes } from '../../Funcoes';

const statusPesquisa = [{ value: '', label: 'TODOS' }, ...selectAtivoInativo];

// periodo padrao do cadastro: o mes atual (como o FormEquipamentosLoc do Firenet).
const pesquisaVazia = {
    EQP_CODIGO: '', CLI_NOME: '', EQP_DESCRICAO: '', EQP_MARCA: '', EQP_MODELO: '', EQP_SERIE: '', EQP_STATUS: '',
    DATAINICIAL: formatarDataFb(primeiroDiaMes()),
    DATAFINAL: formatarDataFb(ultimoDiaMes()),
};

// padroes do AfterInsert da TBEquipamentos do Firenet.
const vazio = {
    EQP_CODIGO: '', EQP_DTCADASTRO: '', EQP_STATUS: 'A', EQP_CLIENTE: '', CLI_NOME: '', EQP_DESCRICAO: '',
    EQP_MARCA: '', EQP_MODELO: '', EQP_SERIE: '', EQP_ANOFAB: '', EQP_ANOMOD: '', EQP_COR: '', EQP_COMBUSTIVEL: '', EQP_CHASSI: '',
    EQP_ACESSORIOS: '', EQP_TAMANHO: '', EQP_LOCALIZACAO: '', EQP_DTGERAL: '', EQP_DTFILTRO: '', EQP_DTLIMPEZA: '',
    EQP_NOTA: '', EQP_DTNOTA: '', EQP_REVENDEDOR: '', EQP_HASH: '', EQP_OBSERVACOES: '',
};

const camposGravados = [
    'EQP_CODIGO', 'EQP_STATUS', 'EQP_CLIENTE', 'EQP_DESCRICAO', 'EQP_MARCA', 'EQP_MODELO', 'EQP_SERIE', 'EQP_ANOFAB', 'EQP_ANOMOD',
    'EQP_COR', 'EQP_COMBUSTIVEL', 'EQP_CHASSI', 'EQP_ACESSORIOS', 'EQP_TAMANHO', 'EQP_LOCALIZACAO', 'EQP_DTGERAL', 'EQP_DTFILTRO',
    'EQP_DTLIMPEZA', 'EQP_NOTA', 'EQP_DTNOTA', 'EQP_REVENDEDOR', 'EQP_OBSERVACOES',
];

// Campos enviados ao salvar.
const transformarDados = (dados) => Object.fromEntries(camposGravados.map((campo) => [campo, dados[campo] ?? '']));

const mapaClientes = { EQP_CLIENTE: 'CLI_CODIGO', CLI_NOME: 'CLI_NOME' };

const textoStatus = (rowData) => rowData.EQP_STATUS==='I' ? 'INATIVO' : 'ATIVO';

function Equipamentos() {
    const { id } = useParams();
    const { logout } = useContext(AuthContext);
    const { localizar, selecionar } = useLocalizar();
    const { listagem, setListagem, carregando, carregarMais, final, listar, erro } = useListagem('firenet/equipamentos', 'Equipamentos listar', logout);
    const { pesquisa, setPesquisa, carregarPesquisa, gravarPesquisa } = usePesquisaSalva('Equipamentos', pesquisaVazia);
    const [ showClientesLoc, setShowClientesLoc ] = useState(false);
    const [ showPlaca, setShowPlaca ] = useState(false);

    const {
        cancelarEdicao,
        cancelarInsercao,
        carregandoRegistro,
        disableFields,
        editar,
        excluir,
        inserir,
        operacao,
        registro: equipamento,
        salvar,
        setOperacao,
        setRegistro: setEquipamento,
        visualizar,
    } = useTabela('firenet/equipamentos', vazio, 'EQP_CODIGO', 'EQP_DESCRICAO', transformarDados);

    // Handlers que chamam os métodos do Hook passando contexto local
    const hSalvar    = () => salvar(listagem, setListagem);
    const hExcluir   = () => excluir(equipamento, () => listar(pesquisa, true));
    const hEditar    = () => editar(equipamento);
    const hListagem  = () => setOperacao('listar');
    const hPesquisar = () => { setOperacao('listar'); gravarPesquisa(pesquisa); listar(pesquisa, true); }

    // /equipamentos/:id abre o equipamento direto.
    useEffect(() => {
        if (Number(id) > 0) visualizar(id);
        else listar(carregarPesquisa(), true);
        //eslint-disable-next-line
    },[id]);

    function reset() {
        setPesquisa(pesquisaVazia);
        gravarPesquisa(pesquisaVazia);
        listar(pesquisaVazia, true);
    };

    const onRowSelect = (event) => {
        visualizar(event.EQP_CODIGO);
    };

    // ConsultarPlaca1Click do Firenet: abre a consulta da placa (EquipamentosPlaca). Na inclusao/edicao, o Cadastrar Placa
    // leva os dados do veiculo para a tela, como o Firenet (descricao e modelo recebem o modelo). O usuario confere e salva.
    const editando = operacao==="inserir" || operacao==="atualizar";

    function cadastrarPlaca(v) {
        setEquipamento((prev) => ({
            ...prev,
            EQP_SERIE: v.PLACA,
            EQP_DESCRICAO: v.MODELO || prev.EQP_DESCRICAO,
            EQP_MARCA: v.MARCA,
            EQP_MODELO: v.MODELO,
            EQP_ANOFAB: v.ANOFAB,
            EQP_ANOMOD: v.ANOMOD,
            EQP_CHASSI: v.CHASSI,
            EQP_COMBUSTIVEL: v.COMBUSTIVEL,
            EQP_COR: v.COR,
        }));
    }
    return <>
        <BarraSuperior />
        <BarraOpcoes titulo="Cadastro de Equipamentos" linkBack="/">
            <PettButton caption="Localizar"       icone="search"    click={hListagem}        condicional={operacao==="visualizar"}/>
            <PettButton caption="Novo"            icone="plus"      click={inserir}          condicional={operacao==="visualizar" || operacao==="listar"}/>
            <PettButton caption="Excluir"         icone="minus"     click={hExcluir}         condicional={operacao==="visualizar"}/>
            <PettButton caption="Editar"          icone="pencil"    click={hEditar}          condicional={operacao==="visualizar"}/>
            <PettButton caption="Consultar Placa" icone="search"    click={() => setShowPlaca(true)}/>
            <PettButton caption="Salvar"          icone="checkmark" click={hSalvar}          condicional={operacao==="inserir" || operacao==="atualizar"}/>
            <PettButton caption="Cancelar"        icone="cancel"    click={cancelarInsercao} condicional={operacao==="inserir"}/>
            <PettButton caption="Cancelar"        icone="cancel"    click={cancelarEdicao}   condicional={operacao==="atualizar"}/>
            <AtualizadoPor usuario={equipamento.EQP_USUARIO} data={equipamento.EQP_DTATUALIZACAO} hora={equipamento.EQP_HRATUALIZACAO} condicional={operacao==="visualizar"}/>
        </BarraOpcoes>

        <PettIf condicional={operacao==="inserir" || operacao==="atualizar" || operacao==="visualizar"}>
            <ColunaCentral left="false" right="false" className="container-fluid pt-3">
                <Loading status={carregandoRegistro}/>
                <PettIf condicional={!carregandoRegistro}>
                    <div className="row g-1 mb-1">
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="CÓDIGO" name="EQP_CODIGO" value={equipamento.EQP_CODIGO} readOnly disabled/>
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="DATA CADASTRO" name="EQP_DTCADASTRO" value={formatarDataStr(equipamento.EQP_DTCADASTRO)} readOnly disabled/>
                        <PettFieldDrop size="col-lg-2 col-md-3 col-sm-6" label="STATUS" name="EQP_STATUS" value={equipamento.EQP_STATUS} set={setEquipamento} options={selectAtivoInativo} readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="HASH" name="EQP_HASH" value={equipamento.EQP_HASH} readOnly disabled/>
                    </div>
                    <div className="row g-1 mb-1">
                        <PettFieldLoc size="col-lg-2 col-md-3 col-sm-4" label="CLIENTE" name="EQP_CLIENTE" value={equipamento.EQP_CLIENTE} set={setEquipamento} keyfilter="int" onClick={() => setShowClientesLoc(true)} onBlur={(e) => localizar(CLIENTES, e.target.value, setEquipamento, mapaClientes)} readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldText size="col-lg-4 col-md-9 col-sm-8" label="NOME CLIENTE" name="CLI_NOME" value={equipamento.CLI_NOME} readOnly disabled/>
                        <PettFieldText size="col-lg-6 col-md-12 col-sm-12" label="DESCRIÇÃO" name="EQP_DESCRICAO" value={equipamento.EQP_DESCRICAO} set={setEquipamento} length="50" readOnly={disableFields} disabled={disableFields}/>
                    </div>
                    <div className="row g-1 mb-1">
                        <PettFieldText size="col-lg-3 col-md-4 col-sm-6" label="MARCA" name="EQP_MARCA" value={equipamento.EQP_MARCA} set={setEquipamento} length="40" readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldText size="col-lg-3 col-md-4 col-sm-6" label="MODELO" name="EQP_MODELO" value={equipamento.EQP_MODELO} set={setEquipamento} length="40" readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldText size="col-lg-3 col-md-4 col-sm-6" label="SÉRIE / PLACA" name="EQP_SERIE" value={equipamento.EQP_SERIE} set={setEquipamento} length="40" upper readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldText size="col-lg-3 col-md-4 col-sm-6" label="ACESSÓRIOS" name="EQP_ACESSORIOS" value={equipamento.EQP_ACESSORIOS} set={setEquipamento} length="40" readOnly={disableFields} disabled={disableFields}/>
                    </div>
                    <div className="row g-1 mb-1">
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="ANO FAB." name="EQP_ANOFAB" value={equipamento.EQP_ANOFAB} set={setEquipamento} keyfilter="int" length="4" readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="ANO MOD." name="EQP_ANOMOD" value={equipamento.EQP_ANOMOD} set={setEquipamento} keyfilter="int" length="4" readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="COMBUSTÍVEL" name="EQP_COMBUSTIVEL" value={equipamento.EQP_COMBUSTIVEL} set={setEquipamento} length="30" readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="COR" name="EQP_COR" value={equipamento.EQP_COR} set={setEquipamento} length="20" readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldText size="col-lg-4 col-md-6 col-sm-12" label="CHASSI" name="EQP_CHASSI" value={equipamento.EQP_CHASSI} set={setEquipamento} length="35" readOnly={disableFields} disabled={disableFields}/>
                    </div>
                    <div className="row g-1 mb-1">
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="TAMANHO" name="EQP_TAMANHO" value={equipamento.EQP_TAMANHO} set={setEquipamento} length="15" readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldText size="col-lg-4 col-md-9 col-sm-6" label="LOCALIZAÇÃO" name="EQP_LOCALIZACAO" value={equipamento.EQP_LOCALIZACAO} set={setEquipamento} length="50" readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldDate size="col-lg-2 col-md-4 col-sm-4" label="DT. GERAL" name="EQP_DTGERAL" value={equipamento.EQP_DTGERAL} set={setEquipamento} readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldDate size="col-lg-2 col-md-4 col-sm-4" label="DT. FILTRO" name="EQP_DTFILTRO" value={equipamento.EQP_DTFILTRO} set={setEquipamento} readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldDate size="col-lg-2 col-md-4 col-sm-4" label="DT. LIMPEZA" name="EQP_DTLIMPEZA" value={equipamento.EQP_DTLIMPEZA} set={setEquipamento} readOnly={disableFields} disabled={disableFields}/>
                    </div>
                    <div className="row g-1 mb-1">
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="NÚM. NOTA" name="EQP_NOTA" value={equipamento.EQP_NOTA} set={setEquipamento} keyfilter="int" readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldDate size="col-lg-2 col-md-3 col-sm-6" label="DT. NOTA" name="EQP_DTNOTA" value={equipamento.EQP_DTNOTA} set={setEquipamento} readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldText size="col-lg-8 col-md-6 col-sm-12" label="REVENDEDOR" name="EQP_REVENDEDOR" value={equipamento.EQP_REVENDEDOR} set={setEquipamento} length="80" readOnly={disableFields} disabled={disableFields}/>
                    </div>
                    <div className="row g-1 mb-1">
                        <PettFieldTextArea size="col-12" label="OBSERVAÇÕES" name="EQP_OBSERVACOES" value={equipamento.EQP_OBSERVACOES} set={setEquipamento} rows="5" readOnly={disableFields} disabled={disableFields}/>
                    </div>
                </PettIf>
            </ColunaCentral>
        </PettIf>

        <PettIf condicional={operacao==="listar" || operacao===""}>
            <ColunaCentral left="false" right="false" className="container-fluid pt-3">
                <div className="row mb-2 g-1">
                    <PettFieldDate size="col-lg-2 col-md-3 col-sm-6" label="CADASTRO DE" name="DATAINICIAL" value={pesquisa.DATAINICIAL} set={setPesquisa}/>
                    <PettFieldDate size="col-lg-2 col-md-3 col-sm-6" label="ATÉ" name="DATAFINAL" value={pesquisa.DATAFINAL} set={setPesquisa}/>
                    <PettFieldText size="col-lg-1 col-md-2 col-sm-12" label="CÓDIGO" name="EQP_CODIGO" value={pesquisa.EQP_CODIGO} set={setPesquisa} keyfilter="int"/>
                    <PettFieldText size="col-lg-4 col-md-4 col-sm-12" label="NOME CLIENTE" name="CLI_NOME" value={pesquisa.CLI_NOME} set={setPesquisa}/>
                    <PettFieldDrop size="col-lg-3 col-md-3 col-sm-12" label="STATUS" name="EQP_STATUS" value={pesquisa.EQP_STATUS} set={setPesquisa} options={statusPesquisa}/>
                    <PettFieldText size="col-lg-3 col-md-3 col-sm-12" label="DESCRIÇÃO" name="EQP_DESCRICAO" value={pesquisa.EQP_DESCRICAO} set={setPesquisa}/>
                    <PettFieldText size="col-lg-3 col-md-3 col-sm-12" label="MARCA" name="EQP_MARCA" value={pesquisa.EQP_MARCA} set={setPesquisa}/>
                    <PettFieldText size="col-lg-3 col-md-3 col-sm-12" label="MODELO" name="EQP_MODELO" value={pesquisa.EQP_MODELO} set={setPesquisa}/>
                    <PettFieldText size="col-lg-3 col-md-3 col-sm-12" label="SÉRIE / PLACA" name="EQP_SERIE" value={pesquisa.EQP_SERIE} set={setPesquisa}/>
                </div>

                <div className="box shadow-sm">
                    <PettButton caption="Pesquisar" icone="search" click={hPesquisar} />
                    <PettButton caption="Limpar" icone="reset" click={reset} />
                </div>

                <PettGrid className="mt-4" listagem={listagem} rowSelect={onRowSelect}>
                    <PettColumn field="EQP_CODIGO" header="Código" sortable></PettColumn>
                    <PettColumn field="EQP_DESCRICAO" header="Descrição" sortable></PettColumn>
                    <PettColumn field="EQP_MARCA" header="Marca" sortable></PettColumn>
                    <PettColumn field="EQP_MODELO" header="Modelo" sortable></PettColumn>
                    <PettColumn field="EQP_SERIE" header="Série / Placa" sortable></PettColumn>
                    <PettColumn field="CLI_NOME" header="Cliente" sortable></PettColumn>
                    <PettColumn field="EQP_STATUS" header="Status" body={textoStatus} sortable align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="EQP_DTCADASTRO" header="Dt. Cadastro" body={(rowData) => formatarDataStr2(rowData,'EQP_DTCADASTRO')} sortable align="center" alignHeader="center"></PettColumn>
                </PettGrid>
                <Sentinela onIntersect={() => carregarMais(operacao, pesquisa)} carregando={carregando} final={final} length={listagem.length} erro={erro} />
            </ColunaCentral>
        </PettIf>

        <EquipamentosPlaca showModal={showPlaca} onCloseModal={() => setShowPlaca(false)} placa={editando ? equipamento.EQP_SERIE : ''}
            codigo={editando ? equipamento.EQP_CODIGO : ''} cadastrar={editando ? cadastrarPlaca : undefined}
            abrir={editando ? undefined : (item) => visualizar(item.EQP_CODIGO)}/>
        <ClientesLoc showModal={showClientesLoc} onCloseModal={(data) => { selecionar(data, setEquipamento, mapaClientes); setShowClientesLoc(false); }}/>
        <Rodape />
    </>
}

export default Equipamentos;
