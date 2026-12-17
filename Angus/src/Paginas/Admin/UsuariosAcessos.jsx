//Atualizacoes:
//2026.11.29 - Criado: acessos do usuario numa empresa (controle de acessos do Phill por rota + op): liberar/bloquear tudo, copiar de outro usuario e aplicar perfil.
//2026.11.29 - Voltar para Usuarios da Empresa quando aberto de la (?origem=empresa).
//2026.12.17 - ?origem=empresa volta para a empresa (/admin/empresas/:id), onde ficaram os usuarios da empresa.
import { useContext, useEffect, useState } from 'react';
import { useParams, useSearchParams } from 'react-router-dom';

import { PettButton } from 'pett-componentes';
import { PettFieldDrop } from 'pett-componentes';
import { PettIf } from 'pett-componentes';
import { PettMensagem } from 'pett-componentes';
import { PettModal } from 'pett-componentes';

import Api from '../../Api';
import { AuthContext } from '../../Contextos/Auth';
import AcessosFuncoes from '../../Componentes/AcessosFuncoes';
import BarraOpcoes from '../../Componentes/BarraOpcoes';
import BarraSuperior from '../../Componentes/BarraSuperior';
import ColunaCentral from '../../Componentes/ColunaCentral';
import Loading from '../../Componentes/Loading';
import Rodape from '../../Componentes/Rodape';
import { tratarCatch } from '../../Funcoes';

function UsuariosAcessos() {
    const { usuario_id, empresa_id } = useParams();
    const [ searchParams ] = useSearchParams();
    // volta para a tela de onde veio: a empresa (?origem=empresa) ou Empresas do Usuario.
    const linkVoltar = searchParams.get('origem') === 'empresa' ? '/admin/empresas/'+empresa_id : '/admin/usuariosempresas/'+usuario_id;
    const { logout } = useContext(AuthContext);
    const [ listagem, setListagem ] = useState([]);
    const [ carregando, setCarregando ] = useState(true);
    const [ cabecalho, setCabecalho ] = useState({ USU_NOME: '', EMP_NOME: '' });
    const [ usuarios, setUsuarios ] = useState([]);
    const [ perfis, setPerfis ] = useState([]);
    const [ escolha, setEscolha ] = useState({ ORIGEM: '', PERFIL: '' });
    const [ showCopiar, setShowCopiar ] = useState(false);
    const [ showPerfil, setShowPerfil ] = useState(false);

    // POST no /admin/acessos com usuario e empresa da tela; devolve o response.data ou null (erro ja mostrado).
    async function postAcessos(op, campos = {}, localErro = 'UsuariosAcessos '+op) {
        const formData = new FormData();
        formData.set('op', op);
        formData.set('USUARIO', usuario_id || '');
        formData.set('EMPRESA', empresa_id || '');
        Object.entries(campos).forEach(([campo, valor]) => formData.set(campo, valor ?? ''));
        try {
            const response = await Api.post('admin/acessos', formData);
            if (response.data.erro === 'S') throw response;
            return response.data;
        } catch (error) {
            tratarCatch(localErro, error, logout);
            return null;
        }
    }

    async function listar() {
        setCarregando(true);
        const dados = await postAcessos('listar');
        if (dados) setListagem(dados.msg);
        setCarregando(false);
    }

    // nomes do usuario e da empresa para o titulo.
    async function getCabecalho() {
        const formData = new FormData();
        formData.set('op', 'listar');
        formData.set('USE_USUARIO', usuario_id || '');
        try {
            const response = await Api.post('admin/usuariosempresas', formData);
            if (response.data.erro === 'S') throw response;
            const registro = response.data.msg.find(item => String(item.USE_EMPRESA) === String(empresa_id));
            if (registro) setCabecalho({ USU_NOME: registro.USU_NOME, EMP_NOME: registro.EMP_NOME });
        } catch (error) {
            tratarCatch('UsuariosAcessos cabecalho', error, logout);
        }
    }

    useEffect(() => {
        getCabecalho();
        listar();
        //eslint-disable-next-line
    }, []);

    async function alterar(registro, valor) {
        const dados = await postAcessos('acesso', { FUNCAO: registro.FUN_CODIGO, ACESSO: valor });
        if (dados) {
            setListagem(atual => atual.map(item => item.FUN_CODIGO === registro.FUN_CODIGO ? { ...item, ACESSO: valor } : item));
        }
    }

    async function todos(valor) {
        const texto = valor === 'S' ? 'liberar todos os acessos' : 'bloquear todos os acessos';
        const confirmou = await PettMensagem.confirmar('Confirma?', 'Tem certeza que deseja '+texto+' deste usuário nesta empresa?');
        if (!confirmou) return;
        const dados = await postAcessos('todos', { ACESSO: valor });
        if (dados) {
            PettMensagem.sucesso('Yessss!', dados.msg);
            listar();
        }
    }

    async function abrirCopiar() {
        const dados = await postAcessos('usuarios');
        if (dados) {
            setUsuarios([ { value: '', label: 'Selecione...' }, ...dados.msg.map(item => ({ value: item.USU_CODIGO, label: item.USU_CODIGO+' - '+item.USU_NOME })) ]);
            setEscolha({ ORIGEM: '', PERFIL: '' });
            setShowCopiar(true);
        }
    }

    async function copiar() {
        if (!escolha.ORIGEM) {
            PettMensagem.aviso('Atenção', 'Escolha o usuário de origem.');
            return;
        }
        const confirmou = await PettMensagem.confirmar('Confirma?', 'Os acessos atuais deste usuário serão substituídos pelos do usuário escolhido.');
        if (!confirmou) return;
        const dados = await postAcessos('copiar', { ORIGEM: escolha.ORIGEM });
        if (dados) {
            PettMensagem.sucesso('Yessss!', dados.msg);
            setShowCopiar(false);
            listar();
        }
    }

    async function abrirPerfil() {
        const formData = new FormData();
        formData.set('op', 'listar');
        formData.set('EMPRESA', empresa_id || '');
        try {
            const response = await Api.post('admin/perfis', formData);
            if (response.data.erro === 'S') throw response;
            setPerfis([ { value: '', label: 'Selecione...' }, ...response.data.msg
                .filter(item => item.PER_STATUS === 'A')
                .map(item => ({ value: item.PER_CODIGO, label: item.PER_DESCRICAO })) ]);
            setEscolha({ ORIGEM: '', PERFIL: '' });
            setShowPerfil(true);
        } catch (error) {
            tratarCatch('UsuariosAcessos perfis', error, logout);
        }
    }

    async function aplicarPerfil() {
        if (!escolha.PERFIL) {
            PettMensagem.aviso('Atenção', 'Escolha o perfil.');
            return;
        }
        const confirmou = await PettMensagem.confirmar('Confirma?', 'Os acessos atuais deste usuário serão substituídos pelos do perfil escolhido.');
        if (!confirmou) return;
        const dados = await postAcessos('perfil', { PERFIL: escolha.PERFIL });
        if (dados) {
            PettMensagem.sucesso('Yessss!', dados.msg);
            setShowPerfil(false);
            listar();
        }
    }

    return <>
        <BarraSuperior />
        <BarraOpcoes titulo="Acessos do Usuário" linkBack={linkVoltar}>
            <PettButton caption="Liberar Tudo"    icone="checkmark" click={() => todos('S')}/>
            <PettButton caption="Bloquear Tudo"   icone="cancel"    click={() => todos('N')}/>
            <PettButton caption="Copiar Usuário"  icone="copy"      click={abrirCopiar}/>
            <PettButton caption="Aplicar Perfil"  icone="user_group" click={abrirPerfil}/>
        </BarraOpcoes>
        <ColunaCentral left="false" right="false" className="container-fluid pt-3">
            <p className="lead">Usuário: <strong>{usuario_id+' - '+cabecalho.USU_NOME}</strong> &nbsp; Empresa: <strong>{empresa_id+' - '+cabecalho.EMP_NOME}</strong></p>
            <Loading status={carregando}/>
            <PettIf condicional={!carregando}>
                <AcessosFuncoes listagem={listagem} alterar={alterar}/>
            </PettIf>
        </ColunaCentral>
        <Rodape />

        <PettModal show={showCopiar} title="Copiar Acessos de Outro Usuário" size="sm" position="top" onHide={() => setShowCopiar(false)}>
            <div className="row g-1">
                <PettFieldDrop size="col-12" label="USUÁRIO DE ORIGEM (MESMA EMPRESA)" name="ORIGEM" value={escolha.ORIGEM} set={setEscolha} options={usuarios}/>
            </div>
            <PettModal.Footer>
                <div className="d-flex gap-1">
                    <PettButton caption="Copiar" icone="copy" click={copiar}/>
                    <PettButton caption="Cancelar" icone="cancel" click={() => setShowCopiar(false)}/>
                </div>
            </PettModal.Footer>
        </PettModal>

        <PettModal show={showPerfil} title="Aplicar Perfil" size="sm" position="top" onHide={() => setShowPerfil(false)}>
            <div className="row g-1">
                <PettFieldDrop size="col-12" label="PERFIL" name="PERFIL" value={escolha.PERFIL} set={setEscolha} options={perfis}/>
            </div>
            <PettModal.Footer>
                <div className="d-flex gap-1">
                    <PettButton caption="Aplicar" icone="checkmark" click={aplicarPerfil}/>
                    <PettButton caption="Cancelar" icone="cancel" click={() => setShowPerfil(false)}/>
                </div>
            </PettModal.Footer>
        </PettModal>
    </>
}

export default UsuariosAcessos;
