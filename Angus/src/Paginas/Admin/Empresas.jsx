//Atualizacoes:
//2026.11.29 - Link para os perfis de acesso da empresa (/admin/empresasperfis).
//2026.12.02 - RESPONSÁVEL: PettFieldLoc com o localizador dos usuarios do Angus (UsuariosLoc) e o nome ao lado.
//2026.12.07 - Ao visualizar a empresa, lista os usuarios dela (op listar de admin/empresasusuarios), com link para a manutencao.
//2026.12.10 - Link para os modulos da empresa (/admin/empresasmodulos).
//2026.12.16 - Coluna Versão da Base e botao Atualizar Versões (op versaobase: le a versao da base de cada empresa).
//2026.12.16 - Campo NOME CURTO PARA IDENTIFICACAO (EMP_NOMECURTO) ao lado do nome.
//2026.12.17 - Badges do Bootstrap (span com className="badge") trocados pelo PettBadge.
//2026.12.17 - Manutencao dos usuarios da empresa nesta tela (antes em /admin/empresasusuarios): associar, editar login no
//             Firenet e vendedor, acesso (PettSwitch), acessos do usuario e excluir. Rota /admin/empresas/:id abre a empresa.
//2026.12.17 - Pesquisa: CNPJ com a mascara opcional (?), procurado pelo comeco, como nos Clientes.
//2026.12.17 - CNPJ com a consulta na Receita (op consultarcnpj de usuario/empresas, como em Minhas Empresas): preenche o nome
//             e, vazio, o nome curto com o nome fantasia.
//2026.12.17 - Modulos (antes /admin/empresasmodulos) e perfis de acesso (antes /admin/empresasperfis) da empresa nesta tela,
//             depois dos usuarios.
import React, { useContext, useEffect, useState } from 'react';
import { Link, useParams } from 'react-router-dom';

import { PettBadge } from 'pett-componentes';
import { PettButton } from 'pett-componentes';
import { PettColumn } from 'pett-componentes';
import { PettFieldDrop } from 'pett-componentes';
import { PettFieldLoc } from 'pett-componentes';
import { PettFieldMask } from 'pett-componentes';
import { PettFieldPass } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettGrid } from 'pett-componentes';
import { PettIcon } from 'pett-componentes';
import { PettIf } from 'pett-componentes';
import { PettMensagem } from 'pett-componentes';
import { PettModal } from 'pett-componentes';
import { PettSwitch } from 'pett-componentes';

import Api from '../../Api';
import { AuthContext } from '../../Contextos/Auth';
import { useListagem } from '../../Hooks/useListagem';
import { useLocalizar, USUARIOS } from '../../Hooks/useLocalizar';
import { useTabela } from '../../Hooks/useTabela';
import AtualizadoPor from '../../Componentes/AtualizadoPor';
import BarraOpcoes from '../../Componentes/BarraOpcoes';
import BarraSuperior from '../../Componentes/BarraSuperior';
import ColunaCentral from '../../Componentes/ColunaCentral';
import Rodape from '../../Componentes/Rodape';
import Loading from '../../Componentes/Loading';
import Sentinela from '../../Componentes/Sentinela';
import UsuariosLoc from './UsuariosLoc';
import VendedoresEmpresaLoc, { buscarVendedorEmpresa } from './VendedoresEmpresaLoc';
import { selectAtivoInativo, selectStatusEmpresas } from '../../Combox';
import { formatarDataStr, formatarDataStr2, formatarHora, getFoneMask, soNumeros, tratarCatch } from '../../Funcoes';

// o USU_NOME da empresa e o nome do responsavel (o visualizar e o listar do Phill trazem pelo join com USUARIOS).
const mapaResponsavel = { EMP_RESPONSAVEL: 'USU_CODIGO', USU_NOME: 'USU_NOME' };
// usuario associado a empresa (USUEMP).
const mapaUsuarios = { USE_USUARIO: 'USU_CODIGO', USU_NOME: 'USU_NOME' };
const associacaoVazia = { USE_FIRENET: '', USE_USUARIO: '', USE_VENDEDOR: '', VEN_NOME: '', USU_NOME: '' };
const perfilVazio = { PER_CODIGO: '', PER_DESCRICAO: '', PER_STATUS: 'A' };

function Empresas() {
    const { id } = useParams();
    const { logout } = useContext(AuthContext);
    const { localizar, selecionar } = useLocalizar();
    const [ showUsuariosLoc, setShowUsuariosLoc ] = useState(false);
    const { listagem, setListagem, carregando, carregarMais, final, listar, erro } = useListagem('admin/empresas', 'Empresas listar', logout);
    const [ pesquisa, setPesquisa ] = useState({ EMP_CODIGO: '', EMP_CNPJ: '', EMP_NOME: '' });
    const vazio = { 
        EMP_API: '', 
        EMP_BASEDADOS: '', 
        EMP_CNPJ: '', 
        EMP_CODIGO: '', 
        EMP_DBPASS: '', 
        EMP_DBUSER: '', 
        EMP_DTATUALIZACAO: '', 
        EMP_DTCADASTRO: '', 
        EMP_FONE1: '', 
        EMP_HASH: '', 
        EMP_HRATUALIZACAO: '', 
        EMP_HRCADASTRO: '', 
        EMP_NOME: '',
        EMP_NOMECURTO: '',
        EMP_RESPONSAVEL: '',
        EMP_STATUS: '',
        USU_NOME: ''
    };
    const {
        cancelarEdicao,
        cancelarInsercao,
        carregandoRegistro,
        disableFields,
        editar,
        excluir,
        inserir,
        operacao, 
        registro: empresa,
        salvar,
        setOperacao,
        setRegistro: setEmpresa,
        visualizar,
    } = useTabela('admin/empresas', vazio, 'EMP_CODIGO', 'EMP_NOME');
    
    // Handlers que chamam os métodos do Hook passando contexto local
    const hSalvar    = () => salvar(listagem, setListagem);
    const hExcluir   = () => excluir(empresa, () => listar(pesquisa, true));
    const hEditar    = () => editar(empresa.EMP_CODIGO);
    const hListagem  = () => setOperacao('listar');
    const hPesquisar = () => { setOperacao('listar'); listar(pesquisa, true); }

    // le o VER_VERSAOBASE da base de cada empresa e grava no EMP_VERSAOBASE (so admin).
    async function atualizarVersoes() {
        if (!(await PettMensagem.confirmar('Versão das bases', 'Ler a versão da base de dados de todas as empresas e atualizar no cadastro?'))) return;
        const formData = new FormData();
        formData.set('op', 'versaobase');
        try {
            PettMensagem.carregando('Lendo as bases...');
            const response = await Api.post('admin/empresas', formData);
            PettMensagem.fechar();
            if (response.data.erro === 'S') throw response;
            const erros = (response.data.msg ?? []).filter((r) => r.OK !== 'S');
            const texto = response.data.aviso + (erros.length ? '\n\n' + erros.map((r) => r.EMP_CODIGO + ' - ' + r.EMP_NOME + ': ' + r.MENSAGEM).join('\n') : '');
            if (erros.length) PettMensagem.aviso('Versão das bases', texto); else PettMensagem.sucesso('Versão das bases', texto);
            listar(pesquisa, true);
        } catch (error) {
            PettMensagem.fechar();
            tratarCatch('Empresas versaobase', error, logout);
        }
    }

    useEffect(() => {
        listar(pesquisa,true);
    },[]);

    // /admin/empresas/:id abre a empresa direto (volta dos acessos do usuario).
    useEffect(() => {
        if (Number(id) > 0) visualizar(id);
        //eslint-disable-next-line
    },[id]);

    // usuarios da empresa visualizada (USUEMP), pela rota admin/empresasusuarios do Phill.
    const [ usuarios, setUsuarios ] = useState([]);
    const [ associacao, setAssociacao ] = useState(associacaoVazia);
    const [ showAssociacao, setShowAssociacao ] = useState(false);
    const [ editandoAssociacao, setEditandoAssociacao ] = useState(false);
    const [ showUsuariosAssocLoc, setShowUsuariosAssocLoc ] = useState(false);
    const [ showVendedoresLoc, setShowVendedoresLoc ] = useState(false);

    async function listarUsuarios(codigo) {
        const formData = new FormData();
        formData.set('op','listar');
        formData.set('USE_EMPRESA',codigo);
        try {
            const response = await Api.post('admin/empresasusuarios',formData);
            if (response.data.erro==='S') throw response;
            setUsuarios(response.data.msg ?? []);
        } catch (error) {
            setUsuarios([]);
            tratarCatch('Empresas usuarios',error,logout);
        }
    }

    useEffect(() => {
        if (operacao!=='visualizar' || !empresa.EMP_CODIGO) { setUsuarios([]); return; }
        listarUsuarios(empresa.EMP_CODIGO);
        //eslint-disable-next-line
    },[operacao, empresa.EMP_CODIGO]);

    function novaAssociacao() {
        setAssociacao(associacaoVazia);
        setEditandoAssociacao(false);
        setShowAssociacao(true);
    }

    // edita a associacao: login no Firenet e vendedor (o usuario nao muda).
    function editarAssociacao(rowData) {
        setAssociacao({ ...associacaoVazia, ...rowData, USE_FIRENET: rowData.USE_FIRENET ?? '', USE_VENDEDOR: rowData.USE_VENDEDOR ?? '', VEN_NOME: rowData.USE_VENDEDOR ? rowData.VEN_NOME : '' });
        setEditandoAssociacao(true);
        setShowAssociacao(true);
    }

    // vendedor digitado: busca o nome na base da empresa.
    async function aplicarVendedor(codigo) {
        if (!codigo) { setAssociacao(prev => ({ ...prev, USE_VENDEDOR: '', VEN_NOME: '' })); return; }
        try {
            const vendedor = await buscarVendedorEmpresa(empresa.EMP_CODIGO, codigo);
            if (!vendedor) {
                PettMensagem.aviso('Ooops!', 'Vendedor ' + codigo + ' não encontrado na empresa.');
                setAssociacao(prev => ({ ...prev, USE_VENDEDOR: '', VEN_NOME: '' }));
                return;
            }
            setAssociacao(prev => ({ ...prev, USE_VENDEDOR: vendedor.VEN_CODIGO, VEN_NOME: vendedor.VEN_NOME }));
        } catch (error) {
            tratarCatch('Empresas vendedor', error, logout);
        }
    }

    async function salvarAssociacao() {
        const formData = new FormData();
        formData.set('op',editandoAssociacao ? 'atualizar' : 'inserir');
        formData.set('USE_EMPRESA',empresa.EMP_CODIGO || '');
        formData.set('USE_FIRENET',associacao.USE_FIRENET || '');
        formData.set('USE_VENDEDOR',associacao.USE_VENDEDOR || '');
        formData.set('USE_USUARIO',associacao.USE_USUARIO || '');
        try {
            const response = await Api.post('admin/empresasusuarios',formData);
            if (response.data.erro==='S') throw response;
            PettMensagem.sucesso('Yessss!',editandoAssociacao ? 'Associação alterada com sucesso.' : 'Usuário associado com sucesso.');
            setShowAssociacao(false);
            listarUsuarios(empresa.EMP_CODIGO);
        } catch (error) {
            tratarCatch('Empresas salvar usuario',error,logout);
        }
    }

    async function excluirAssociacao(rowData) {
        if (!(await PettMensagem.confirmar('Confirma Exclusão?','Tirar o usuário '+rowData.USE_USUARIO+' - '+rowData.USU_NOME+' desta empresa?'))) return;
        const formData = new FormData();
        formData.set('op','excluir');
        formData.set('USE_EMPRESA',rowData.USE_EMPRESA);
        formData.set('USE_USUARIO',rowData.USE_USUARIO);
        try {
            const response = await Api.post('admin/empresasusuarios',formData);
            if (response.data.erro==='S') throw response;
            PettMensagem.sucesso('Yessss!',response.data.msg);
            listarUsuarios(empresa.EMP_CODIGO);
        } catch (error) {
            tratarCatch('Empresas excluir usuario',error,logout);
        }
    }

    async function alterarAcesso(e, rowData) {
        const acesso = e.value===true ? 'S' : 'N';
        const formData = new FormData();
        formData.set('op','acesso');
        formData.set('USE_EMPRESA',rowData.USE_EMPRESA);
        formData.set('USE_USUARIO',rowData.USE_USUARIO);
        formData.set('USE_ACESSO',acesso);
        try {
            const response = await Api.post('admin/empresasusuarios',formData);
            if (response.data.erro==='S') throw response;
            setUsuarios(prev => prev.map(registro => String(registro.USE_USUARIO)===String(rowData.USE_USUARIO) ? { ...registro, USE_ACESSO: acesso } : registro));
        } catch (error) {
            tratarCatch('Empresas acesso usuario',error,logout);
        }
    }

    const bodyAcesso = (rowData) => {
        return (
            <div className="d-flex justify-content-center align-items-center gap-1 text-nowrap">
                <PettSwitch checked={rowData.USE_ACESSO==='S'} onChange={(e) => alterarAcesso(e, rowData)}/>
                <PettIf condicional={rowData.USE_ACESSO==='P'}>
                    <PettBadge variant="yellow" className="flex-shrink-0">PENDENTE</PettBadge>
                </PettIf>
            </div>
        );
    }

    const opcoesUsuario = (rowData) => {
        return (
            <div className="d-flex justify-content-center align-items-center gap-1">
                <Link to="" onClick={() => editarAssociacao(rowData)} title="Editar (login no Firenet e vendedor)"><PettIcon name="pencil"/></Link>
                <Link to={'/admin/usuariosacessos/'+rowData.USE_USUARIO+'/'+rowData.USE_EMPRESA+'?origem=empresa'} title="Acessos do Usuário na Empresa"><PettIcon name="security_lock"/></Link>
                <Link to="" onClick={() => excluirAssociacao(rowData)} title="Tirar o usuário da empresa"><PettIcon name="trash"/></Link>
            </div>
        );
    }

    // consulta o CNPJ na Receita (op consultarcnpj de usuario/empresas, BrasilAPI pelo Phill), como em Minhas Empresas.
    // Pela lupa sempre; ao sair do campo, so quando o CNPJ mudou desde a ultima consulta.
    const [ cnpjConsultado, setCnpjConsultado ] = useState('');
    const [ consultandoCnpj, setConsultandoCnpj ] = useState(false);
    async function consultarCnpj(lupa) {
        const cnpj = soNumeros(empresa.EMP_CNPJ);
        if (cnpj.length!==14) {
            if (lupa) PettMensagem.aviso('Ooopss!','Digite o CNPJ completo.');
            return;
        }
        if (!lupa && cnpj===cnpjConsultado) return;
        setCnpjConsultado(cnpj);
        setConsultandoCnpj(true);
        const formData = new FormData();
        formData.set('op','consultarcnpj');
        formData.set('EMP_CNPJ',empresa.EMP_CNPJ);
        try {
            const response = await Api.post('usuario/empresas',formData);
            if (response.data.erro==='S') throw response;
            const dados = response.data.msg;
            setEmpresa(atual => ({ ...atual, EMP_NOME: dados.EMP_NOME || atual.EMP_NOME, EMP_NOMECURTO: atual.EMP_NOMECURTO || dados.FANTASIA || '' }));
            if (dados.CADASTRADA==='S' && operacao==='inserir')
                PettMensagem.aviso('Empresa já cadastrada','Já existe uma empresa com este CNPJ no sistema.');
            else if (dados.SITUACAO && dados.SITUACAO!=='ATIVA')
                PettMensagem.aviso('Atenção','Situação do CNPJ na Receita Federal: '+dados.SITUACAO+'.');
        } catch (error) {
            tratarCatch('Empresas consultarCnpj',error,logout);
        }
        setConsultandoCnpj(false);
    }

    // modulos da empresa (EMPRESASMODULOS), pela rota admin/modulos.
    const [ modulos, setModulos ] = useState([]);
    // perfis de acesso da empresa, pela rota admin/perfis.
    const [ perfis, setPerfis ] = useState([]);
    const [ perfil, setPerfil ] = useState(perfilVazio);
    const [ showPerfil, setShowPerfil ] = useState(false);

    // POST no endpoint com a op e os campos; devolve o response.data ou null (erro ja mostrado).
    async function postAdmin(endpoint, op, campos = {}) {
        const formData = new FormData();
        formData.set('op', op);
        Object.entries(campos).forEach(([campo, valor]) => formData.set(campo, valor ?? ''));
        try {
            const response = await Api.post(endpoint, formData);
            if (response.data.erro === 'S') throw response;
            return response.data;
        } catch (error) {
            tratarCatch('Empresas '+endpoint+' '+op, error, logout);
            return null;
        }
    }

    async function listarModulos(codigo) {
        const dados = await postAdmin('admin/modulos', 'empresa', { EMPRESA: codigo });
        setModulos(dados?.msg ?? []);
    }

    async function alterarModulo(registro, valor) {
        const dados = await postAdmin('admin/modulos', 'acesso', { EMPRESA: empresa.EMP_CODIGO, MODULO: registro.MOD_CODIGO, ACESSO: valor });
        if (dados) setModulos(dados.msg ?? []);
    }

    async function listarPerfis(codigo) {
        const dados = await postAdmin('admin/perfis', 'listar', { EMPRESA: codigo });
        setPerfis(dados?.msg ?? []);
    }

    function novoPerfil() {
        setPerfil(perfilVazio);
        setShowPerfil(true);
    }

    function editarPerfil(registro) {
        setPerfil({ PER_CODIGO: registro.PER_CODIGO, PER_DESCRICAO: registro.PER_DESCRICAO, PER_STATUS: registro.PER_STATUS });
        setShowPerfil(true);
    }

    async function salvarPerfil() {
        const dados = perfil.PER_CODIGO
            ? await postAdmin('admin/perfis', 'atualizar', perfil)
            : await postAdmin('admin/perfis', 'inserir', { PER_EMPRESA: empresa.EMP_CODIGO, PER_DESCRICAO: perfil.PER_DESCRICAO });
        if (dados) {
            PettMensagem.sucesso('Yessss!', perfil.PER_CODIGO ? 'Perfil atualizado.' : 'Perfil cadastrado. Marque as funções dele em Funções do Perfil.');
            setShowPerfil(false);
            listarPerfis(empresa.EMP_CODIGO);
        }
    }

    async function excluirPerfil(registro) {
        if (!(await PettMensagem.confirmar('Confirma Exclusão?', 'Tem certeza que deseja excluir o perfil '+registro.PER_DESCRICAO+'? Os usuários que já receberam o perfil não mudam.'))) return;
        const dados = await postAdmin('admin/perfis', 'excluir', { PER_CODIGO: registro.PER_CODIGO });
        if (dados) {
            PettMensagem.sucesso('Yessss!', dados.msg);
            listarPerfis(empresa.EMP_CODIGO);
        }
    }

    useEffect(() => {
        if (operacao!=='visualizar' || !empresa.EMP_CODIGO) { setModulos([]); setPerfis([]); return; }
        listarModulos(empresa.EMP_CODIGO);
        listarPerfis(empresa.EMP_CODIGO);
        //eslint-disable-next-line
    },[operacao, empresa.EMP_CODIGO]);

    const bodyModuloAcesso = (registro) => (
        <div className="d-flex justify-content-center align-items-center">
            <PettSwitch checked={registro.ACESSO==='S'} onChange={(e) => alterarModulo(registro, e.value===true ? 'S' : 'N')}/>
        </div>
    );

    const bodyAtivoInativo = (campo) => (registro) => (
        <React.Fragment>
            <PettIf condicional={registro[campo]==='A'}>
                <PettBadge variant="green">ATIVO</PettBadge>
            </PettIf>
            <PettIf condicional={registro[campo]==='I'}>
                <PettBadge variant="red">INATIVO</PettBadge>
            </PettIf>
        </React.Fragment>
    );

    const opcoesPerfil = (registro) => (
        <div className="d-flex justify-content-center align-items-center gap-1">
            <Link to={'/admin/perfisacessos/'+registro.PER_CODIGO} title="Funções do Perfil"><PettIcon name="key_security"/></Link>
            <Link to="" onClick={() => editarPerfil(registro)} title="Editar"><PettIcon name="pencil"/></Link>
            <Link to="" onClick={() => excluirPerfil(registro)} title="Excluir"><PettIcon name="trash"/></Link>
        </div>
    );

    function reset() {
        const pesquisaVazia = { EMP_CODIGO: '', EMP_CNPJ: '', EMP_NOME: '' };
        setPesquisa(pesquisaVazia);
        listar(pesquisaVazia, true);
    };

    const onRowSelect = (event) => {
        visualizar(event.EMP_CODIGO);
    };

    const bodyStatus = (rowData) => {
        return (
            <React.Fragment>
                <PettIf condicional={rowData.EMP_STATUS==='A'}>
                    <PettBadge variant="green">ATIVA</PettBadge>
                </PettIf>
                <PettIf condicional={rowData.EMP_STATUS==='I'}>
                    <PettBadge variant="red">INATIVA</PettBadge>
                </PettIf>
                <PettIf condicional={rowData.EMP_STATUS==='N'}>
                    <PettBadge variant="blue">NOVA</PettBadge>
                </PettIf>
            </React.Fragment>
        );
    }

    const bodyHash = (rowData) => {
        return (
            <React.Fragment>
                <code>{rowData.EMP_HASH}</code>
            </React.Fragment>
        );
    }

    return <>
        <BarraSuperior />
        <BarraOpcoes titulo="Cadastro de Empresas" linkBack="/">
            <PettButton caption="Localizar" icone="search"    click={hListagem}        condicional={operacao==="visualizar"}/>
            <PettButton caption="Novo"      icone="plus"      click={inserir}          condicional={operacao==="visualizar"}/>
            <PettButton caption="Excluir"   icone="minus"     click={hExcluir}         condicional={operacao==="visualizar"}/>
            <PettButton caption="Editar"    icone="pencil"    click={hEditar}          condicional={operacao==="visualizar"}/>
            <PettButton caption="Salvar"    icone="checkmark" click={hSalvar}          condicional={operacao==="inserir" || operacao==="atualizar"}/>
            <PettButton caption="Cancelar"  icone="cancel"    click={cancelarInsercao} condicional={operacao==="inserir"}/>
            <PettButton caption="Cancelar"  icone="cancel"    click={cancelarEdicao}   condicional={operacao==="atualizar"}/>
            <PettButton caption="Novo"      icone="plus"      click={inserir}          condicional={operacao==="listar" || operacao===""}/>
            <PettButton caption="Atualizar Versões" icone="synchronize" click={atualizarVersoes} condicional={operacao==="listar" || operacao===""}/>
            <AtualizadoPor usuario={''} data={empresa.EMP_DTATUALIZACAO} hora={empresa.EMP_HRATUALIZACAO} condicional={operacao==="visualizar"}/>
        </BarraOpcoes>

        <PettIf condicional={operacao==="inserir" || operacao==="atualizar" || operacao==="visualizar"}>
            <ColunaCentral left="false" right="false" className="container-fluid pt-3">
                <Loading status={carregando}/>
                <PettIf condicional={!carregando}>
                    <div className="row g-1 mb-1">
                        <PettFieldText size="col-lg-2 col-md-2 col-sm-6" label="CÓDIGO" name="EMP_CODIGO" value={empresa.EMP_CODIGO} readOnly disabled/>
                        <PettFieldText size="col-lg-2 col-md-2 col-sm-6" label="DATA CADASTRO" name="EMP_DTCADASTRO" value={formatarDataStr(empresa.EMP_DTCADASTRO)} readOnly disabled/>
                        <PettFieldText size="col-lg-2 col-md-2 col-sm-6" label="HORA CADASTRO" name="EMP_HRCADASTRO" value={formatarHora(empresa.EMP_HRCADASTRO)} readOnly disabled/>
                        <PettFieldText size="col-lg-2 col-md-2 col-sm-6" label="DATA ATUALIZAÇÃO" name="EMP_DTATUALIZACAO" value={formatarDataStr(empresa.EMP_DTATUALIZACAO)} readOnly disabled/>
                        <PettFieldText size="col-lg-2 col-md-2 col-sm-6" label="HORA ATUALIZAÇÃO" name="EMP_HRATUALIZACAO" value={formatarHora(empresa.EMP_HRATUALIZACAO)} readOnly disabled/>
                        <PettFieldDrop size="col-lg-2 col-md-2 col-sm-6" label="STATUS" name="EMP_STATUS" value={empresa.EMP_STATUS} set={setEmpresa} readOnly={disableFields} disabled={disableFields} options={selectStatusEmpresas}/>
                        <PettFieldText size="col-lg-4 col-md-6 col-sm-12" label="NOME" name="EMP_NOME" value={empresa.EMP_NOME} set={setEmpresa} readOnly={disableFields} disabled={disableFields} upper={false}/>
                        <PettFieldText size="col-lg-3 col-md-6 col-sm-12" label="NOME CURTO PARA IDENTIFICAÇÃO" name="EMP_NOMECURTO" value={empresa.EMP_NOMECURTO} set={setEmpresa} length={50} readOnly={disableFields} disabled={disableFields} upper={false}/>
                        <PettFieldLoc size="col-lg-2 col-md-6 col-sm-6" label="CNPJ" name="EMP_CNPJ" value={empresa.EMP_CNPJ} set={setEmpresa} mask="99.999.999/9999-99" carregando={consultandoCnpj} onClick={() => consultarCnpj(true)} onBlur={() => consultarCnpj(false)} readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldMask size="col-lg-2 col-md-6 col-sm-6" label="FONE" name="EMP_FONE1" value={empresa.EMP_FONE1} set={setEmpresa} readOnly={disableFields} disabled={disableFields} mask={getFoneMask(empresa.EMP_FONE1)}/>
                    </div>
                    <div className="row g-1 mb-1">
                        <PettFieldLoc size="col-lg-2 col-md-2 col-sm-3" label="RESPONSÁVEL" name="EMP_RESPONSAVEL" value={empresa.EMP_RESPONSAVEL} set={setEmpresa} keyfilter="int" onClick={() => setShowUsuariosLoc(true)} onBlur={(e) => localizar(USUARIOS, e.target.value, setEmpresa, mapaResponsavel)} readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldText size="col-lg-3 col-md-4 col-sm-9" label="NOME RESPONSÁVEL" name="USU_NOME" value={empresa.USU_NOME} readOnly disabled/>
                        <PettFieldText size="col-lg-6 col-md-6 col-sm-12" label="BASE DE DADOS" name="EMP_BASEDADOS" value={empresa.EMP_BASEDADOS} set={setEmpresa} readOnly={disableFields} disabled={disableFields} upper={false}/>
                    </div>
                    <div className="row g-1">
                        <PettFieldText size="col-lg-2 col-md-3 col-sm-6" label="DB USER" name="EMP_DBUSER" value={empresa.EMP_DBUSER} set={setEmpresa} readOnly={disableFields} disabled={disableFields} upper={false}/>
                        <PettFieldPass size="col-lg-2 col-md-3 col-sm-6" label="DB PASS" name="EMP_DBPASS" value={empresa.EMP_DBPASS} set={setEmpresa} readOnly={disableFields} disabled={disableFields}/>
                        <PettFieldText size="col-lg-7 col-md-6 col-sm-6" label="API" name="EMP_API" value={empresa.EMP_API} set={setEmpresa} readOnly={disableFields} disabled={disableFields} upper={false}/>
                        <PettFieldText size="col-lg-6 col-md-6 col-sm-6" label="HASH" name="EMP_HASH" value={empresa.EMP_HASH} set={setEmpresa} readOnly disabled />
                    </div>

                    <PettIf condicional={operacao==="visualizar"}>
                        <div className="d-flex align-items-center gap-2 mt-3 mb-1">
                            <span className="fw-bold">Usuários da empresa</span>
                            <PettButton caption="Associar Usuário" icone="plus" click={novaAssociacao}/>
                        </div>
                        <PettIf condicional={usuarios.length===0}>
                            <div className="small">Nenhum usuário nesta empresa.</div>
                        </PettIf>
                        <PettIf condicional={usuarios.length>0}>
                            <PettGrid listagem={usuarios}>
                                <PettColumn field="USE_ACESSO" header="Acesso" body={bodyAcesso} align="center" alignHeader="center"></PettColumn>
                                <PettColumn field="USE_USUARIO" header="Usuário" sortable></PettColumn>
                                <PettColumn field="USU_NOME" header="Nome Usuário" sortable></PettColumn>
                                <PettColumn field="USU_EMAIL" header="Email" sortable></PettColumn>
                                <PettColumn field="USU_FONE1" header="Fone"></PettColumn>
                                <PettColumn field="USE_FIRENET" header="Usuário no Firenet" sortable></PettColumn>
                                <PettColumn field="USE_VENDEDOR" header="Vendedor" sortable></PettColumn>
                                <PettColumn field="VEN_NOME" header="Nome Vendedor" sortable></PettColumn>
                                <PettColumn body={opcoesUsuario} header="Opções" exportable={false} align="center" alignHeader="center"></PettColumn>
                            </PettGrid>
                        </PettIf>

                        <div className="d-flex align-items-center gap-2 mt-4 mb-1">
                            <span className="fw-bold">Módulos da empresa</span>
                            <span className="small">Os usuários veem a mudança no menu ao entrar de novo ou ao trocar de empresa.</span>
                        </div>
                        <PettGrid listagem={modulos} emptyMessage="Nenhum módulo cadastrado.">
                            <PettColumn field="ACESSO" header="Habilitado" body={bodyModuloAcesso} align="center" alignHeader="center"></PettColumn>
                            <PettColumn field="MOD_CODIGO" header="Código"></PettColumn>
                            <PettColumn field="MOD_DESCRICAO" header="Módulo"></PettColumn>
                            <PettColumn field="MOD_STATUS" header="Status" body={bodyAtivoInativo('MOD_STATUS')} align="center" alignHeader="center"></PettColumn>
                            <PettColumn field="EMM_DTATUALIZACAO" header="Dt. Atualização" body={(registro) => formatarDataStr2(registro,'EMM_DTATUALIZACAO')} align="center" alignHeader="center"></PettColumn>
                            <PettColumn field="USU_APELIDO" header="Atualizado Por"></PettColumn>
                        </PettGrid>

                        <div className="d-flex align-items-center gap-2 mt-4 mb-1">
                            <span className="fw-bold">Perfis de acesso da empresa</span>
                            <PettButton caption="Novo Perfil" icone="plus" click={novoPerfil}/>
                        </div>
                        <PettGrid className="mb-4" listagem={perfis} emptyMessage="Nenhum perfil cadastrado.">
                            <PettColumn field="PER_CODIGO" header="Código" sortable></PettColumn>
                            <PettColumn field="PER_DESCRICAO" header="Descrição" sortable></PettColumn>
                            <PettColumn field="PER_STATUS" header="Status" body={bodyAtivoInativo('PER_STATUS')} align="center" alignHeader="center"></PettColumn>
                            <PettColumn field="PER_DTATUALIZACAO" header="Dt. Atualização" body={(registro) => formatarDataStr2(registro,'PER_DTATUALIZACAO')} align="center" alignHeader="center"></PettColumn>
                            <PettColumn field="PER_USUARIO" header="Atualizado Por"></PettColumn>
                            <PettColumn body={opcoesPerfil} header="Opções" exportable={false} align="center" alignHeader="center"></PettColumn>
                        </PettGrid>
                    </PettIf>
                </PettIf>
            </ColunaCentral>
        </PettIf>

        <PettIf condicional={operacao==="listar" || operacao===""}>
            <ColunaCentral left="false" right="false" className="container-fluid pt-3">
                <div className="row mb-2 g-1">
                    <PettFieldText size="col-lg-2 col-md-2 col-sm-6" label="CÓDIGO" name="EMP_CODIGO" value={pesquisa.EMP_CODIGO} set={setPesquisa} keyfilter="int"/>
                    <PettFieldMask size="col-lg-2 col-md-2 col-sm-6" label="CNPJ" name="EMP_CNPJ" value={pesquisa.EMP_CNPJ} set={setPesquisa} mask="?99.999.999/9999-99"/>
                    <PettFieldText size="col-lg-6 col-md-6 col-sm-12" label="NOME" name="EMP_NOME" value={pesquisa.EMP_NOME} set={setPesquisa} />
                </div>

                <div className="box shadow-sm">
                    <PettButton caption="Pesquisar" icone="search" click={hPesquisar} />
                    <PettButton caption="Limpar" icone="reset" click={reset} />
                </div>

                <PettGrid className="mt-4" listagem={listagem} rowSelect={onRowSelect}>
                    <PettColumn field="EMP_CODIGO" header="Código" sortable ></PettColumn>
                    <PettColumn field="EMP_CNPJ" header="CNPJ" sortable ></PettColumn>
                    <PettColumn field="EMP_NOME" header="Nome" sortable ></PettColumn>
                    <PettColumn field="USU_NOME" header="Responsável" sortable ></PettColumn>
                    <PettColumn field="EMP_STATUS" header="Status" body={bodyStatus} align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="EMP_BASEDADOS" header="Base de Dados"></PettColumn>
                    <PettColumn field="EMP_VERSAOBASE" header="Versão da Base" sortable align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="EMP_DTCADASTRO" header="Cadastro" body={(rowData) => formatarDataStr2(rowData,'EMP_DTCADASTRO')} sortable align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="EMP_DTATUALIZACAO" header="Atualização" body={(rowData) => formatarDataStr2(rowData,'EMP_DTATUALIZACAO')} sortable align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="EMP_HASH" header="Hash" body={bodyHash}></PettColumn>
                </PettGrid>
                <Sentinela onIntersect={() => carregarMais(operacao, pesquisa)} carregando={carregando} final={final} length={listagem.length} erro={erro}/>
            </ColunaCentral>
        </PettIf>
        <Rodape />
        <UsuariosLoc showModal={showUsuariosLoc} onCloseModal={(data) => { selecionar(data, setEmpresa, mapaResponsavel); setShowUsuariosLoc(false); }}/>

        <PettModal show={showAssociacao} size="lg" title={editandoAssociacao ? 'Editar Associação' : 'Associar Usuário'} position="top">
            <div className="row g-1 mb-1">
                <PettFieldLoc size="col-2" label="USUÁRIO" name="USE_USUARIO" value={associacao.USE_USUARIO} set={setAssociacao} keyfilter="int" onClick={() => setShowUsuariosAssocLoc(true)} onBlur={(e) => localizar(USUARIOS, e.target.value, setAssociacao, mapaUsuarios)} disabled={editandoAssociacao}/>
                <PettFieldText size="col-10" label="NOME USUÁRIO" name="USU_NOME" value={associacao.USU_NOME} readOnly disabled/>
            </div>
            <div className="row g-1 mb-1">
                <PettFieldLoc size="col-2" label="VENDEDOR" name="USE_VENDEDOR" value={associacao.USE_VENDEDOR} set={setAssociacao} keyfilter="int" onClick={() => setShowVendedoresLoc(true)} onBlur={(e) => aplicarVendedor(e.target.value)}/>
                <PettFieldText size="col-10" label="NOME VENDEDOR (VAZIO = NÃO É VENDEDOR NA EMPRESA)" name="VEN_NOME" value={associacao.VEN_NOME} readOnly disabled/>
            </div>
            <div className="row g-1 mb-1">
                <PettFieldText size="col-12" label="LOGIN NO FIRENET" name="USE_FIRENET" value={associacao.USE_FIRENET} set={setAssociacao}/>
            </div>
            <PettModal.Footer>
                <div className="d-flex gap-1">
                    <PettButton caption="Salvar" icone="checkmark" click={salvarAssociacao}/>
                    <PettButton caption="Cancelar" icone="cancel" click={() => setShowAssociacao(false)}/>
                </div>
            </PettModal.Footer>
        </PettModal>
        <PettModal show={showPerfil} title={perfil.PER_CODIGO ? 'Editar Perfil' : 'Novo Perfil'} size="lg" position="top" onHide={() => setShowPerfil(false)}>
            <div className="row g-1">
                <PettFieldText size="col-9" label="DESCRIÇÃO" name="PER_DESCRICAO" value={perfil.PER_DESCRICAO} set={setPerfil} upper/>
                <PettFieldDrop size="col-3" label="STATUS" name="PER_STATUS" value={perfil.PER_STATUS} set={setPerfil} options={selectAtivoInativo} disabled={!perfil.PER_CODIGO}/>
            </div>
            <PettModal.Footer>
                <div className="d-flex gap-1">
                    <PettButton caption="Salvar" icone="checkmark" click={salvarPerfil}/>
                    <PettButton caption="Cancelar" icone="cancel" click={() => setShowPerfil(false)}/>
                </div>
            </PettModal.Footer>
        </PettModal>
        <UsuariosLoc showModal={showUsuariosAssocLoc} onCloseModal={(data) => { selecionar(data, setAssociacao, mapaUsuarios); setShowUsuariosAssocLoc(false); }}/>
        <PettIf condicional={showVendedoresLoc}>
            <VendedoresEmpresaLoc showModal={showVendedoresLoc} empresa={empresa.EMP_CODIGO}
                onCloseModal={(data) => { setShowVendedoresLoc(false); if (data.LOC) setAssociacao(prev => ({ ...prev, USE_VENDEDOR: data.VEN_CODIGO, VEN_NOME: data.VEN_NOME })); }}/>
        </PettIf>
    </>
}

export default Empresas;