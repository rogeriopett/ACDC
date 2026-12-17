//Atualizacoes:
//2026.12.10 - Refeita: avisos e cartoes do dia (op inicio de /firenet/dashboard), favoritos (USUARIOSFAVORITOS), recentes
//             e todas as telas do menu da empresa por grupo (antes eram 24 atalhos fixos, fora dos modulos e dos acessos).
//2026.12.10 - Icone so pelo MEN_ICONE do menu (saiu o mapa link -> icone do IconesTelas.js).
//2026.12.16 - Caixa da IAsmin no cabecalho: a pergunta abre a tela /iasmin ja consultando (?pergunta=).
import { useCallback, useContext, useEffect, useMemo, useState } from 'react';
import { Link, useNavigate } from 'react-router-dom';

import { PettAlert } from 'pett-componentes';
import { PettButton } from 'pett-componentes';
import { PettFieldSearch } from 'pett-componentes';
import { PettIcon } from 'pett-componentes';
import { PettIf } from 'pett-componentes';

import Api from '../Api';
import { AuthContext } from '../Contextos/Auth';
import { useMenu } from '../Contextos/Menu';
import BarraOpcoes from '../Componentes/BarraOpcoes';
import BarraSuperior from '../Componentes/BarraSuperior';
import { normalizar } from '../Componentes/BuscaTelas';
import Rodape from '../Componentes/Rodape';
import { formatarMoedaStr, tratarCatch } from '../Funcoes';
import './Principal.css';

function saudacao() {
    const hora = new Date().getHours();
    if (hora < 12) return 'Bom dia';
    if (hora < 18) return 'Boa tarde';
    return 'Boa noite';
}

/** Ícone da tela: o MEN_ICONE do menu ou, sem ele, uma pasta. */
const iconeTela = (tela) => tela?.icone || 'folder';

/** Link para a tela: rota interna pelo React Router, link externo em <a>. */
function LinkTela({ tela, className, children }) {
    if (/^https?:\/\//i.test(tela.link)) {
        return <a href={tela.link} target={tela.target || '_blank'} rel="noreferrer" className={className}>{children}</a>;
    }
    return <Link to={tela.link} target={tela.target === '_blank' ? '_blank' : undefined} className={className}>{children}</Link>;
}

function Estrela({ marcada, onClick }) {
    return (
        <button type="button" className={'inicio-estrela' + (marcada ? ' marcada' : '')} onClick={onClick}
                aria-label={marcada ? 'Tirar dos favoritos' : 'Marcar como favorito'}>
            <PettIcon name={marcada ? 'star_filled' : 'star'} size="18" mono={!marcada}/>
        </button>
    );
}

function Principal() {
    const { logout, usuario, empresaSelecionada } = useContext(AuthContext);
    const { telas, favoritos, alternarFavorito, recentes, abrirBusca } = useMenu();
    const [ inicio, setInicio ] = useState({ CARTOES: [], AVISOS: [] });
    const [ carregando, setCarregando ] = useState(true);
    const [ erro, setErro ] = useState('');
    const [ filtro, setFiltro ] = useState('');
    const [ pergunta, setPergunta ] = useState('');
    const navigate = useNavigate();

    // a pergunta vai para a tela da IAsmin, que consulta ao abrir; sem pergunta, so abre a tela.
    function perguntarIasmin() {
        const texto = pergunta.trim();
        navigate(texto ? '/iasmin?pergunta=' + encodeURIComponent(texto) : '/iasmin');
    }

    const carregar = useCallback(async () => {
        setCarregando(true);
        setErro('');
        const formData = new FormData();
        formData.set('op', 'inicio');
        formData.set('empresa', empresaSelecionada.value);
        try {
            const response = await Api.post('firenet/dashboard', formData);
            if (response.data.erro === 'S') throw response;
            setInicio({ CARTOES: response.data.msg?.CARTOES || [], AVISOS: response.data.msg?.AVISOS || [] });
        } catch (error) {
            const data = error?.data || error?.response?.data;
            if (data?.token === 'expirado') { logout(); return; }
            if (error?.code === 'ECONNABORTED' || error?.code === 'ERR_CANCELED') return;
            //o resumo não é essencial: o erro fica na própria página, sem janela.
            if (data?.msg) setErro(data.msg);
            else tratarCatch('Principal inicio', error, logout);
        } finally {
            setCarregando(false);
        }
    }, [empresaSelecionada.value, logout]);

    useEffect(() => { carregar(); }, [carregar]);

    const telasFavoritas = useMemo(() =>
        favoritos.map(codigo => telas.find(tela => tela.codigo === codigo)).filter(Boolean),
    [favoritos, telas]);

    //todas as telas por grupo (na ordem do menu), filtradas pelo texto.
    const grupos = useMemo(() => {
        const palavras = normalizar(filtro).split(/\s+/).filter(Boolean);
        const mapa = new Map();
        telas.forEach(tela => {
            const texto = normalizar(tela.descricao + ' ' + tela.grupo);
            if (!palavras.every(palavra => texto.includes(palavra))) return;
            if (!mapa.has(tela.grupo)) mapa.set(tela.grupo, []);
            mapa.get(tela.grupo).push(tela);
        });
        return [...mapa.entries()];
    }, [telas, filtro]);

    const primeiroNome = (usuario?.nome || '').trim().split(' ')[0];
    const hoje = new Date().toLocaleDateString('pt-BR', { weekday: 'long', day: 'numeric', month: 'long' });

    return <>
        <BarraSuperior />
        <BarraOpcoes titulo="Início">
            <PettButton caption="Ir para..." icone="search" click={abrirBusca}/>
            <PettButton caption="Atualizar" icone="circular_arrows" click={() => carregar()} disabled={carregando}/>
        </BarraOpcoes>

        <div className="container inicio py-3">
            <div className="d-flex flex-wrap align-items-end justify-content-between gap-3 mb-3">
                <div className="inicio-cabecalho">
                    <h1>{saudacao()}{primeiroNome ? ', ' + primeiroNome : ''}</h1>
                    <div className="inicio-subtitulo">{hoje} · {empresaSelecionada.label}</div>
                </div>

                {/* IAsmin: consultas aos dados da empresa com inteligencia artificial */}
                <div className="inicio-iasmin">
                    <div className="inicio-iasmin-titulo">
                        <PettIcon name="intelligence" size="18"/>
                        <span><strong>IAsmin</strong> · pergunte sobre os dados da empresa</span>
                    </div>
                    <div className="d-flex gap-1">
                        <PettFieldSearch size="flex-grow-1" name="pergunta" value={pergunta} onChange={setPergunta} upper={false}
                            placeholder="Ex.: quais os 10 clientes que mais compraram este ano?" onKeyDown={(e) => { if (e.key === 'Enter') perguntarIasmin(); }}/>
                        <PettButton caption="Perguntar" icone="AI" click={perguntarIasmin}/>
                    </div>
                </div>
            </div>

            {/* avisos */}
            {inicio.AVISOS.map((aviso, i) => (
                <PettAlert key={i} variant={aviso.NIVEL} className="mb-2">
                    {aviso.TEXTO}
                    {aviso.LINK && <> <Link to={aviso.LINK} className="inicio-aviso-link">Abrir</Link></>}
                </PettAlert>
            ))}
            <PettIf condicional={!!erro}>
                <PettAlert variant="orange" className="mb-2">Não foi possível carregar o resumo do dia: {erro}</PettAlert>
            </PettIf>

            {/* cartoes do dia */}
            <PettIf condicional={carregando || inicio.CARTOES.length > 0}>
                <h2 className="inicio-secao">Hoje</h2>
                <div className="inicio-cartoes mb-4">
                    {carregando && !inicio.CARTOES.length
                        ? [0, 1, 2, 3].map(i => <div key={i} className="inicio-cartao carregando" aria-hidden="true"/>)
                        : inicio.CARTOES.map(cartao => (
                            <Link key={cartao.CHAVE} to={cartao.LINK || '/'} className="inicio-cartao">
                                <span className="inicio-cartao-titulo">{cartao.TITULO}</span>
                                <span className="inicio-cartao-valor">
                                    {cartao.FORMATO === 'moeda' ? formatarMoedaStr(cartao.VALOR) : Number(cartao.VALOR || 0).toLocaleString('pt-BR')}
                                </span>
                                <span className="inicio-cartao-detalhe">{cartao.DETALHE}</span>
                            </Link>
                        ))}
                </div>
            </PettIf>

            {/* favoritos e recentes */}
            <div className="row g-4 mb-4">
                <div className="col-lg-8">
                    <h2 className="inicio-secao">Favoritos</h2>
                    {telasFavoritas.length === 0
                        ? <div className="inicio-vazio">Marque as telas que você mais usa com a estrela <PettIcon name="star" size="14" mono/> na lista abaixo.</div>
                        : <div className="d-flex flex-wrap">
                            {telasFavoritas.map(tela => (
                                <div key={tela.codigo} className="inicio-favorito">
                                    <LinkTela tela={tela}>
                                        <div className="atalho-box"><PettIcon name={iconeTela(tela)} size="36"/><span>{tela.descricao}</span></div>
                                    </LinkTela>
                                    <Estrela marcada onClick={() => alternarFavorito(tela.codigo)}/>
                                </div>
                            ))}
                        </div>}
                </div>
                <div className="col-lg-4">
                    <h2 className="inicio-secao">Recentes</h2>
                    {recentes.length === 0
                        ? <div className="inicio-vazio">As telas que você abrir aparecem aqui.</div>
                        : <div className="inicio-recentes">
                            {recentes.map(tela => (
                                <LinkTela key={tela.codigo} tela={tela} className="inicio-recente">
                                    <PettIcon name={iconeTela(tela)} size="20"/>
                                    <span>{tela.descricao}</span>
                                </LinkTela>
                            ))}
                        </div>}
                </div>
            </div>

            {/* todas as telas */}
            <div className="d-flex flex-wrap align-items-end justify-content-between gap-2 mb-2">
                <h2 className="inicio-secao mb-0">Todas as telas</h2>
                <div className="inicio-filtro">
                    <PettFieldSearch name="filtro" value={filtro} onChange={setFiltro} placeholder="Filtrar telas" upper={false}/>
                </div>
            </div>
            <div className="inicio-grupos mb-5">
                {grupos.map(([grupo, lista]) => (
                    <div key={grupo} className="inicio-grupo">
                        <div className="inicio-grupo-titulo">{grupo}</div>
                        {lista.map(tela => (
                            <div key={tela.codigo} className="inicio-tela">
                                <LinkTela tela={tela} className="inicio-tela-link">
                                    <PettIcon name={iconeTela(tela)} size="20"/>
                                    <span>{tela.descricao}</span>
                                </LinkTela>
                                <Estrela marcada={favoritos.includes(tela.codigo)} onClick={() => alternarFavorito(tela.codigo)}/>
                            </div>
                        ))}
                    </div>
                ))}
                {grupos.length === 0 && <div className="inicio-vazio">{filtro ? 'Nenhuma tela encontrada.' : 'Carregando o menu...'}</div>}
            </div>
        </div>
        <Rodape/>
    </>
}

export default Principal;
