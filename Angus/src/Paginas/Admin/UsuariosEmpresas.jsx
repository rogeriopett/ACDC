//Atualizacoes:
//2026.11.29 - Link para os acessos do usuario em cada empresa (/admin/usuariosacessos).
//2026.12.02 - Vendedor do usuario na empresa (USE_VENDEDOR, localizador VendedoresEmpresaLoc), edicao da associacao (op atualizar)
//             e colunas de vendedor na grade.
//2026.12.17 - Badges do Bootstrap (span com className="badge") trocados pelo PettBadge.
import React, { useContext, useEffect, useState } from 'react';
import { Link, useParams } from 'react-router-dom';

import { PettBadge } from 'pett-componentes';
import { PettButton } from 'pett-componentes';
import { PettColumn } from 'pett-componentes';
import { PettFieldLoc } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettGrid } from 'pett-componentes';
import { PettIcon } from 'pett-componentes';
import { PettIf } from 'pett-componentes';
import { PettMensagem } from 'pett-componentes';
import { PettModal } from 'pett-componentes';
import { PettSwitch } from 'pett-componentes';

import Api from '../../Api';
import { AuthContext } from '../../Contextos/Auth';
import { useLocalizar, EMPRESAS } from '../../Hooks/useLocalizar';
import BarraOpcoes from '../../Componentes/BarraOpcoes';
import BarraSuperior from '../../Componentes/BarraSuperior';
import ColunaCentral from '../../Componentes/ColunaCentral';
import EmpresasLoc from './EmpresasLoc';
import Rodape from '../../Componentes/Rodape';
import VendedoresEmpresaLoc, { buscarVendedorEmpresa } from './VendedoresEmpresaLoc';
import { tratarCatch } from '../../Funcoes';

const mapaEmpresas = { USE_EMPRESA: 'EMP_CODIGO', EMP_NOME: 'EMP_NOME' };

const registroVazio = { USE_ACESSO: '', USE_FIRENET: '', USE_EMPRESA: '', USE_USUARIO: '', USE_VENDEDOR: '', VEN_NOME: '', EMP_NOME: '' };

function UsuariosEmpresas() {
    const { usuario_id } = useParams();
    const { logout } = useContext(AuthContext);
    const { localizar, selecionar } = useLocalizar();
    const [ listagem, setListagem ] = useState([]);
    const [ carregando, setCarregando ] = useState(true);
    const [ usuario, setUsuario ] = useState({});
    const [ usuarioEmpresa, setUsuarioEmpresa ] = useState({ ...registroVazio, USE_ACESSO: 'S' });
    const [ showNovo, setShowNovo ] = useState(false);
    const [ editando, setEditando ] = useState(false);
    const [ showEmpresasLoc, setShowEmpresasLoc ] = useState(false);
    const [ showVendedoresLoc, setShowVendedoresLoc ] = useState(false);

    async function listar() {
        setCarregando(true);    
        var formData = new FormData();
        formData.set('op','listar');
        formData.set('USE_USUARIO',usuario_id);
        try {
            const response = await Api.post('admin/usuariosempresas',formData);
            if (response.data.erro==='N') {
                setListagem(response.data.msg);
                setCarregando(false);
            } else {
                response.data.token==='expirado'?logout():PettMensagem.erro('Ah nãooooo!',response.data.msg);
            }
        } catch (error) {
            tratarCatch('UsuariosEmpresas listar',error,logout);
            setCarregando(false);
        }
    }

    async function getUsuario() {
        const formData = new FormData();
        formData.set('op','visualizar');
        formData.set('USU_CODIGO',usuario_id || '');
        try {
            const response = await Api.post('admin/usuarios',formData);
            if (response.data.erro==='N') {
                setUsuario(response.data.msg);
            }
            else {
                response.data.token==='expirado'?logout():PettMensagem.erro('Ah nãooooo!',response.data.msg);
            }
        } catch (error) {
            tratarCatch('UsuariosEmpresas getUsuario',error,logout);
            setCarregando(false);
        }
    }

    useEffect(() => {
        getUsuario();
        listar();
        //eslint-disable-next-line
    },[]);

    function registroNulo() {
        setUsuarioEmpresa(registroVazio);
    }

    function novo() {
        registroNulo();
        setEditando(false);
        setShowNovo(true);
    }

    // edita a associacao: login no Firenet e vendedor (a empresa nao muda).
    function editar(rowData) {
        setUsuarioEmpresa({ ...registroVazio, ...rowData, USE_FIRENET: rowData.USE_FIRENET ?? '', USE_VENDEDOR: rowData.USE_VENDEDOR ?? '', VEN_NOME: rowData.USE_VENDEDOR ? rowData.VEN_NOME : '' });
        setEditando(true);
        setShowNovo(true);
    }

    // vendedor digitado: busca o nome na base da empresa.
    async function aplicarVendedor(codigo) {
        if (!codigo) { setUsuarioEmpresa(prev => ({ ...prev, USE_VENDEDOR: '', VEN_NOME: '' })); return; }
        try {
            const vendedor = await buscarVendedorEmpresa(usuarioEmpresa.USE_EMPRESA, codigo);
            if (!vendedor) {
                PettMensagem.aviso('Ooops!', 'Vendedor ' + codigo + ' não encontrado na empresa.');
                setUsuarioEmpresa(prev => ({ ...prev, USE_VENDEDOR: '', VEN_NOME: '' }));
                return;
            }
            setUsuarioEmpresa(prev => ({ ...prev, USE_VENDEDOR: vendedor.VEN_CODIGO, VEN_NOME: vendedor.VEN_NOME }));
        } catch (error) {
            tratarCatch('UsuariosEmpresas vendedor', error, logout);
        }
    }
    
    async function excluir(item) {
        const confirmou = await PettMensagem.confirmar('Confirma Exclusão?','Tem certeza que deseja excluir '+item.EMP_NOME+'?');
        if (confirmou) {
            const formData = new FormData();
            formData.set('op','excluir');
            formData.set('USE_EMPRESA',item.USE_EMPRESA);
            formData.set('USE_USUARIO',item.USE_USUARIO);
            try {
                const response = await Api.post('admin/usuariosempresas',formData);
                if (response.data.erro==='N') {
                    PettMensagem.sucesso('Yessss!',response.data.msg);
                    registroNulo();
                    listar();
                } else {
                    response.data.token==='expirado'?logout():PettMensagem.erro('Ah nãooooo!',response.data.msg);
                }
            } catch (error) {
                tratarCatch('UsuariosEmpresas excluir',error,logout);
            }
        }
    }

    async function salvar() {
        const formData = new FormData();
        formData.set('op',editando ? 'atualizar' : 'inserir');
        formData.set('USE_EMPRESA',usuarioEmpresa.USE_EMPRESA || '');
        formData.set('USE_FIRENET',usuarioEmpresa.USE_FIRENET || '');
        formData.set('USE_VENDEDOR',usuarioEmpresa.USE_VENDEDOR || '');
        formData.set('USE_USUARIO',usuario.USU_CODIGO || '');
        try {
            const response = await Api.post('admin/usuariosempresas',formData);
            if (response.data.erro==='N') {
                PettMensagem.sucesso('Yessss!',editando ? 'Associação alterada com sucesso.' : 'Empresa cadastrada com sucesso.');
                registroNulo();
                setShowNovo(false);
                listar();
            } 
            if (response.data.erro==='S') {
                response.data.token==='expirado'?logout():PettMensagem.erro('Ah nãooooo!',response.data.msg);
            }
        } catch (error) {
            tratarCatch('UsuariosEmpresas salvar',error,logout);
        }
    }

    async function setAcesso(e,empresa) {
        const formData = new FormData();
        formData.set('op','acesso');
        formData.set('USE_EMPRESA',empresa || '');
        formData.set('USE_USUARIO',usuario_id || '');
        formData.set('USE_ACESSO',e.value===true?'S':'N');
        try {
            const response = await Api.post('admin/usuariosempresas',formData);
            if (response.data.erro==='N') {
                const listagemAtualizada = listagem.map(registro => {
                    //retorna o registro com o campo atualizado.
                    if (String(registro.USE_EMPRESA) === String(empresa) && String(registro.USE_USUARIO) === String(usuario_id)) {
                        return {...registro, USE_ACESSO: e.value===true?'S':'N'}
                    }    
                    //retorna o registro original.
                    return registro;
                });
                setListagem(listagemAtualizada);
            } 
            if (response.data.erro==='S') {
                response.data.token==='expirado'?logout():PettMensagem.erro('Ah nãooooo!',response.data.msg);
            }
        } catch (error) {
            tratarCatch('UsuariosEmpresas setAcesso',error,logout);
        }
    }

    const opcoesAcesso = (rowData) => {
        return <>
            <div className="d-flex justify-content-center align-items-center">
                <PettSwitch checked={rowData.USE_ACESSO==="S"} onChange={(e) => setAcesso(e,rowData.USE_EMPRESA)} />
            </div>
        </>
    }

    const opcoesRegistro = (rowData) => {
        return <>
            <div className="d-flex justify-content-center align-items-center gap-2">
                <Link to="" onClick={() => editar(rowData)} title="Editar (login no Firenet e vendedor)"><PettIcon name="pencil"/></Link>
                <Link to={'/admin/usuariosacessos/'+rowData.USE_USUARIO+'/'+rowData.USE_EMPRESA} title="Acessos do Usuário na Empresa"><PettIcon name="key_security"/></Link>
                <Link to="" onClick={() => excluir({USE_EMPRESA: rowData.USE_EMPRESA, USE_USUARIO: rowData.USE_USUARIO, EMP_NOME: rowData.EMP_NOME})} title="Excluir"><PettIcon name="trash"/></Link>
            </div>
        </>
    }

    const bodyStatus = (rowData) => {
        return (
            <React.Fragment>
                <PettIf condicional={rowData.EMP_STATUS==='A'}>
                    <PettBadge variant="green">ATIVA</PettBadge>
                </PettIf>
                <PettIf condicional={rowData.EMP_STATUS==='I'}>
                    <PettBadge variant="blue">INATIVA</PettBadge>
                </PettIf>
                <PettIf condicional={rowData.EMP_STATUS==='N'}>
                    <PettBadge variant="blue">NOVA</PettBadge>
                </PettIf>
            </React.Fragment>
        );
    }

    return <>
        <BarraSuperior />
        <BarraOpcoes titulo="Empresas do Usuário" linkBack="/admin/usuarios">
            <PettButton caption="Novo" icone="plus" click={novo}/>
        </BarraOpcoes>
        <ColunaCentral left="false" right="false" className="container-fluid pt-3">
            <PettIf condicional={carregando===false}>
                <p className="lead">Empresas associadas ao usuario: <strong>{usuario.USU_CODIGO+' - '+usuario.USU_NOME}</strong></p>
                <PettGrid className="mt-4" listagem={listagem}>
                    <PettColumn field="USE_ACESSO" header="Acesso" body={opcoesAcesso} align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="EMP_STATUS" header="Status Emp" body={bodyStatus} align="center" alignHeader="center"></PettColumn>
                    <PettColumn field="USE_EMPRESA" header="Empresa" sortable ></PettColumn>
                    <PettColumn field="EMP_NOME" header="Nome Empresa" sortable ></PettColumn>
                    <PettColumn field="EMP_FONE1" header="Fone" ></PettColumn>
                    <PettColumn field="USE_FIRENET" header="Login no Firenet" ></PettColumn>
                    <PettColumn field="USE_VENDEDOR" header="Vendedor" sortable ></PettColumn>
                    <PettColumn field="VEN_NOME" header="Nome Vendedor" sortable ></PettColumn>
                    <PettColumn body={opcoesRegistro} header="Opções" exportable={false} align="center" alignHeader="center"></PettColumn>
                </PettGrid>
            </PettIf>
        </ColunaCentral>
        <Rodape />

        <PettModal show={showNovo} title={editando ? 'Editar Associação' : 'Associar Empresas'} size="lg" position="top">
            <div className="row g-1 mb-1">
                <PettFieldLoc size="col-2" label="EMPRESA" name="USE_EMPRESA" value={usuarioEmpresa.USE_EMPRESA} set={setUsuarioEmpresa} keyfilter="int" onClick={() => setShowEmpresasLoc(true)} onBlur={(e) => localizar(EMPRESAS, e.target.value, setUsuarioEmpresa, mapaEmpresas)} disabled={editando}/>
                <PettFieldText size="col-10" label="EMPRESA" name="EMP_NOME" value={usuarioEmpresa.EMP_NOME} readOnly disabled/>
            </div>
            <div className="row g-1 mb-1">
                <PettFieldLoc size="col-2" label="VENDEDOR" name="USE_VENDEDOR" value={usuarioEmpresa.USE_VENDEDOR} set={setUsuarioEmpresa} keyfilter="int" onClick={() => setShowVendedoresLoc(true)} onBlur={(e) => aplicarVendedor(e.target.value)} disabled={!usuarioEmpresa.USE_EMPRESA}/>
                <PettFieldText size="col-10" label="NOME VENDEDOR (VAZIO = NÃO É VENDEDOR NA EMPRESA)" name="VEN_NOME" value={usuarioEmpresa.VEN_NOME} readOnly disabled/>
            </div>
            <div className="row g-1 mb-1">
                <PettFieldText size="col-12" label="LOGIN NO FIRENET" name="USE_FIRENET" value={usuarioEmpresa.USE_FIRENET} set={setUsuarioEmpresa}/>
            </div>
            <PettModal.Footer>
                <div className="d-flex gap-1">
                    <PettButton caption="Salvar" icone="checkmark" click={salvar} />
                    <PettButton caption="Cancelar" icone="cancel" click={() => setShowNovo(false) } />
                </div>
            </PettModal.Footer>
        </PettModal>
        <EmpresasLoc showModal={showEmpresasLoc} onCloseModal={(data) => { selecionar(data, setUsuarioEmpresa, mapaEmpresas); setShowEmpresasLoc(false); }}/>
        <PettIf condicional={showVendedoresLoc}>
            <VendedoresEmpresaLoc showModal={showVendedoresLoc} empresa={usuarioEmpresa.USE_EMPRESA}
                onCloseModal={(data) => { setShowVendedoresLoc(false); if (data.LOC) setUsuarioEmpresa(prev => ({ ...prev, USE_VENDEDOR: data.VEN_CODIGO, VEN_NOME: data.VEN_NOME })); }}/>
        </PettIf>
    </>
}

export default UsuariosEmpresas;