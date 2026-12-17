//Atualizacoes:
//2026.12.10 - Busca de telas: botão da lupa e Ctrl+K (o BuscaTelas fica aqui, presente em todas as telas).
//2026.12.16 - Logo da empresa selecionada (EMP_LOGOSVG, op logosvg de firenet/empresa) no lugar da logo fixa; sem logo, a da Runtime.
//2026.12.16 - Logo da empresa com fundo branco e borda arredondada, como na tela /empresa (42 px: a barra tem altura minima de 48 px, que nao muda).
//2026.12.16 - Nome da empresa com reticencias (encolhe com a tela antes de a barra colapsar).
//2026.12.16 - Enquanto busca a logo da empresa (troca de empresa), a marca fica vazia, sem a logo da Runtime.
//2026.12.16 - Logo guardada tambem no sessionStorage e empresa lida da sessao antes de o Auth restaurar: o reload da troca de empresa nao mostra a logo da Runtime.
//2026.12.16 - Logo: so guarda resposta valida (falha nao fica no cache), chave nova no sessionStorage e uma busca por empresa de cada vez.
//2026.12.16 - atualizarLogoEmpresa: a tela da empresa troca a logo e a barra mostra a nova sem recarregar.
//2026.12.16 - Mostra o nome curto da empresa (EMP_NOMECURTO, nomecurto do login); sem ele, a razao social. O title continua com a razao social.
//2026.12.17 - obterLogoEmpresa: a logo da empresa pelo mesmo cache, para outras telas (Caixa NFC-e).
import { useContext, useEffect, useState } from 'react';
import { Link } from 'react-router-dom';

import { PettAvatar } from 'pett-componentes';
import { PettButton } from 'pett-componentes';
import { PettMensagem } from 'pett-componentes';
import { PettMenuBar } from 'pett-componentes';
import { PettMenuSlider } from 'pett-componentes';
import { PettMenuSliderPerfil } from 'pett-componentes';
import { PettTopBar } from 'pett-componentes';

import Api from '../Api';
import { AuthContext } from '../Contextos/Auth';
import { useMenu } from '../Contextos/Menu';
import BuscaTelas from './BuscaTelas';
import Configuracoes from './Configuracoes';
import Logomarca from './Logomarca';
import Logo from "../Imagens/logo_runtime_dark.svg";

// logos ja buscadas, por empresa (a barra remonta a cada tela). Vazio = a empresa nao tem logo.
// Tambem ficam no sessionStorage (para o F5). So guarda resposta valida do Phill: falha nao fica guardada.
const logosEmpresas = new Map();
const CHAVE_LOGO = 'logoEmpresaSvg_';
// buscas em andamento, por empresa (o StrictMode do desenvolvimento roda o efeito duas vezes).
const buscasLogo = new Map();

/** Busca a logo no Phill. Devolve a data URL ('' = a empresa nao tem logo) ou null se a busca falhou. */
function buscarLogo(empresa) {
    if (buscasLogo.has(empresa)) return buscasLogo.get(empresa);
    const busca = (async () => {
        const formData = new FormData();
        formData.set('op', 'logosvg');
        formData.set('empresa', empresa);
        try {
            const response = await Api.post('firenet/empresa', formData);
            if (response.data.erro !== 'N') return null;
            const url = svgParaUrl(response.data.msg);
            guardarLogo(empresa, url);
            return url;
        } catch {
            return null;  //sem mensagem: a logo nao e essencial
        } finally {
            buscasLogo.delete(empresa);
        }
    })();
    buscasLogo.set(empresa, busca);
    return busca;
}

function lerLogoGuardada(empresa) {
    if (logosEmpresas.has(empresa)) return logosEmpresas.get(empresa);
    try {
        const url = sessionStorage.getItem(CHAVE_LOGO + empresa);
        if (url !== null) { logosEmpresas.set(empresa, url); return url; }
    } catch { /* sem sessionStorage */ }
    return undefined;
}

function guardarLogo(empresa, url) {
    logosEmpresas.set(empresa, url);
    try { sessionStorage.setItem(CHAVE_LOGO + empresa, url); } catch { /* cheio ou bloqueado: fica so no Map */ }
}

/** Empresa da sessao gravada, para a barra nao mostrar a logo da Runtime enquanto o Auth restaura a sessao (reload). */
function empresaDaSessao() {
    try {
        if (!localStorage.getItem('token')) return '';
        return JSON.parse(localStorage.getItem('empresaSelecionada') || '{}').value || '';
    } catch { return ''; }
}

/** Logo SVG da empresa (texto) como data URL: no <img> o SVG nao executa script. */
export const svgParaUrl = (svg) => svg ? 'data:image/svg+xml;charset=utf-8,' + encodeURIComponent(svg) : '';

/** Troca a logo guardada da empresa (ex.: depois do envio em /empresa) e avisa a barra que esta na tela. */
export function atualizarLogoEmpresa(empresa, svg) {
    const url = svgParaUrl(svg);
    guardarLogo(empresa, url);
    window.dispatchEvent(new CustomEvent('angus-logo-empresa', { detail: { empresa, url } }));
}

/** Logo da empresa como data URL ('' = sem logo ou a busca falhou), pelo mesmo cache da barra (ex.: Caixa NFC-e). */
export async function obterLogoEmpresa(empresa) {
    if (!empresa) return '';
    const guardada = lerLogoGuardada(empresa);
    if (guardada !== undefined) return guardada;
    return (await buscarLogo(empresa)) ?? '';
}

/** Avatar do usuário: abre o painel de configurações. */
function AvatarConfig({ usuario, mostrarNome, onClick }) {
    return (
        <button type="button" aria-label="Configurações" onClick={onClick}
                style={{ background: 'none', border: 0, padding: 0, color: 'inherit', display: 'flex', alignItems: 'center', gap: 8 }}>
            <PettAvatar src={usuario.avatar} nome={usuario.nome} size="sm" anel />
            {/* <img src={usuario.avatar} className="rounded-circle" alt="" style={{ maxHeight: '35px' }} /> */}
            {mostrarNome && <span className="text-nowrap font-roboto">{usuario.nome}</span>}
        </button>
    );
}

function BarraSuperior() {
    const { logado, empresaSelecionada, logout, usuario } = useContext(AuthContext);
    const { menuData, abrirBusca } = useMenu();
    const [ configAberto, setConfigAberto ] = useState(false);
    const empresa = logado === true ? empresaSelecionada?.value : empresaDaSessao();
    const [ logoEmpresa, setLogoEmpresa ] = useState(() => empresa ? (lerLogoGuardada(empresa) ?? null) : '');  //null = buscando

    //logo da empresa selecionada: uma busca por empresa enquanto a pagina estiver aberta.
    useEffect(() => {
        if (!empresa) { setLogoEmpresa(''); return; }
        const guardada = lerLogoGuardada(empresa);
        if (guardada !== undefined) { setLogoEmpresa(guardada); return; }
        setLogoEmpresa(null);  //enquanto busca, nem a logo antiga nem a da Runtime
        let ativo = true;
        //falhou: mostra a da Runtime nesta tela, sem guardar (a proxima tela tenta de novo).
        buscarLogo(empresa).then((url) => { if (ativo) setLogoEmpresa(url ?? ''); });
        return () => { ativo = false; };
    }, [empresa]);

    //logo trocada na tela da empresa.
    useEffect(() => {
        const trocar = (e) => { if (e.detail.empresa === empresa) setLogoEmpresa(e.detail.url); };
        window.addEventListener('angus-logo-empresa', trocar);
        return () => window.removeEventListener('angus-logo-empresa', trocar);
    }, [empresa]);

    //Ctrl+K (Cmd+K no Mac) abre a busca de telas.
    useEffect(() => {
        if (logado !== true) return;
        const tecla = (e) => {
            if ((e.ctrlKey || e.metaKey) && e.key.toLowerCase() === 'k') {
                e.preventDefault();
                abrirBusca();
            }
        };
        window.addEventListener('keydown', tecla);
        return () => window.removeEventListener('keydown', tecla);
    }, [logado, abrirBusca]);

    async function sair() {
        const confirmou = await PettMensagem.confirmar('Confirma','Quer sair do sistema?');
        if (confirmou) {
            logout();
        }
    }

    const abrirConfig = () => setConfigAberto(true);

    return <>
      <PettTopBar
            marca={<Link to="/" className="text-reset text-decoration-none d-flex align-items-center">
                {logoEmpresa === null
                    ? <span style={{ display: 'block', width: 150, height: 42 }}/>
                    : logoEmpresa
                    ? <img src={logoEmpresa} alt={empresaSelecionada?.label || 'Logo'} className="shadow-sm" style={{ height: 42, maxWidth: 220, objectFit: 'contain', display: 'block', boxSizing: 'border-box', padding: '2px 6px', background: '#fff', border: '1px solid #dee2e6', borderRadius: 6 }}/>
                    : <Logomarca src={Logo} width="150" />}
            </Link>}

            // Menu horizontal ao lado da marca; colapsado, some (quem abre o menu é o hambúrguer, na direita).
            esquerda={({ colapsado }) => colapsado ? null : <PettMenuBar data={menuData} />}

            direita={({ colapsado }) => (
                <div className="d-flex align-items-center gap-3">
                    {logado === true && <PettButton icone="search" click={abrirBusca} />}

                    {/* nome da empresa encolhe com a tela (reticencias) antes de a barra colapsar; o nome inteiro fica no title */}
                    {!colapsado && <span className="text-nowrap font-roboto" title={empresaSelecionada.label}
                                         style={{ display: 'block', maxWidth: 'clamp(120px, calc(100vw - 1000px), 420px)', overflow: 'hidden', textOverflow: 'ellipsis' }}>
                                       {empresaSelecionada.nomecurto || empresaSelecionada.label}
                                   </span>}

                    {logado === true && <AvatarConfig usuario={usuario} mostrarNome={!colapsado} onClick={abrirConfig} />}

                    {!colapsado && <PettButton caption="Sair" icone="shutdown" click={sair} />}

                    {colapsado && (
                        <PettMenuSlider
                            data={menuData}
                            trigger={
                                <PettButton icone="menu" icoSize="25"/>
                                // <button type="button" aria-label="Menu" style={{ background: 'none', border: 0, padding: 4, color: 'inherit' }}>
                                //     <PettIcon name="menu" size="25" />
                                // </button>
                            }
                            cabecalho={<img src={Logo} height={28} />}
                            perfil={({ fechar }) =>
                                logado ? (
                                    <PettMenuSliderPerfil avatar={usuario.avatar} nome={usuario.nome} email={usuario.login}>
                                        <PettButton caption="Meus dados" link="/profile" onClick={fechar} />
                                        <PettButton caption="Sair" variant="red" onClick={() => { fechar(); sair(); }} />
                                    </PettMenuSliderPerfil>
                                ) : (
                                    <PettMenuSliderPerfil>
                                        <PettButton caption="Acessar" link="/login" onClick={fechar} />
                                        <PettButton caption="Criar conta" link="/cadastro" onClick={fechar} />
                                    </PettMenuSliderPerfil>
                                )
                            }
                        />
                    )}
                </div>
            )}
        />

        {/* O painel de configurações fica fora da barra: ele não tem botão próprio, quem abre é o avatar. */}
        <Configuracoes show={configAberto} onShow={abrirConfig} onHide={() => setConfigAberto(false)} />

        {logado === true && <BuscaTelas />}


       {/* <PettTopBar
            layout={{
                esquerda: ["marca", "menu"],
                direita: ["empresa", "avatar", "sair", "hamburguer"],
            }}
            marca={<Link to="/"><Logomarca src={Logo} width="150" /></Link>}
            menu={menuData}
            avatar={logado ? { src: usuario.avatar, nome: usuario.nome, mostrarNome: true, onClick: () => setConfigAberto(true) } : undefined}
            pecas={{
                empresa: <span className="text-nowrap">{empresaSelecionada.nomecurto || empresaSelecionada.label}</span>,
                sair: <PettButton caption="Sair" icone="shutdown" click={sair} />,
            }}
            ocultarAoColapsar={["menu", "empresa", "sair"]}
            iconeMenu={<PettIcon name="menu" size="25" />}
            slider={{
                cabecalho: <img src={Logo} height={28} />,
                perfil: ({ fechar }) =>
                    logado ? (
                        <PettMenuSliderPerfil avatar={usuario.avatar} nome={usuario.nome} email={usuario.login}>
                            <PettButton caption="Meus dados" link="/profile" onClick={fechar} />
                            <PettButton caption="Sair" variant="red" onClick={() => { fechar(); sair(); }} />
                        </PettMenuSliderPerfil>
                    ) : (
                        <PettMenuSliderPerfil>
                            <PettButton caption="Acessar" link="/login" onClick={fechar} />
                            <PettButton caption="Criar conta" link="/cadastro" onClick={fechar} />
                        </PettMenuSliderPerfil>
                    ),
            }}
        />
        <Configuracoes show={configAberto} onShow={() => setConfigAberto(true)} onHide={() => setConfigAberto(false)} /> */}

        {/* <header className="barra sticky-top">
            <nav className="navbar navbar-expand-xl barra">
                <div className="container-fluid">
                    <Link className="navbar-brand" to="/">
                        <Logomarca src={Logo} width="150"/>
                    </Link>

                    <div className="d-flex align-items-center">
                        <PettIf condicional={logado===true}>
                            <a className="barra-link d-block d-xl-none" href="#" role="button" aria-label="Configurações" onClick={(e) => { e.preventDefault(); setConfigAberto(true); }}>
                                <img src={usuario.avatar} className='rounded-circle me-2' alt='' style={{maxHeight: '35px'}}/>
                            </a>
                        </PettIf> */}

                        {/* Hambúrguer: o próprio navbar-toggler é o trigger do slider (o Bootstrap o esconde acima do breakpoint) */}
                        {/* <PettMenuSlider
                            data={menuData}
                            trigger={<button className="navbar-toggler" type="button" aria-label="Menu"><PettIcon name="menu" size="25"/></button>}
                            cabecalho={<img src={Logo} height={28} />}
                            perfil={({ fechar }) =>
                                logado ? (
                                    <PettMenuSliderPerfil avatar={usuario.avatar} nome={usuario.nome} email={usuario.login}>
                                        <PettButton caption="Meus dados" link="/profile" onClick={fechar} >
                                        <PettButton caption="Sair" variant="red" onClick={() => { fechar(); sair(); }} >
                                    </PettMenuSliderPerfil>
                                ) : (
                                    <PettMenuSliderPerfil>
                                        <PettButton caption="Acessar" link="/login" onClick={fechar} >
                                        <PettButton caption="Criar conta" link="/cadastro" onClick={fechar} >
                                    </PettMenuSliderPerfil>
                                )
                            }
                        />
                    </div>

                    <div className="navbar-collapse collapse" id="barramenu2">
                        <div className="w-100 d-flex justify-content-between align-items-center">
                            <div className="me-auto">
                                <PettMenuBar data={menuData}/>
                            </div>
                            <span className="me-3 text-nowrap">{empresaSelecionada.nomecurto || empresaSelecionada.label}</span>
                            <div className="text-nowrap me-2">
                                <Configuracoes show={configAberto} onShow={() => setConfigAberto(true)} onHide={() => setConfigAberto(false)}/>
                            </div>
                            <div className="d-flex align-items-center text-nowrap">
                                <PettButton caption="Sair" icone="shutdown" click={sair}/>
                            </div>
                        </div>
                    </div>
                </div>
            </nav>
        </header> */}
    </>
}

export default BarraSuperior;