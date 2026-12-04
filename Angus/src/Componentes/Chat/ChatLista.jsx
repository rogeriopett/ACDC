//Atualizacoes:
//2026.12.02 - Criado: lista de conversas no estilo do WhatsApp Web (avatar, nome, previa, hora e nao lidas). Generico: candidato ao
//             pett-componentes (PettChat).
//2026.12.03 - foto no item (src do PettAvatar; sem foto, as iniciais).
import { useEffect, useRef } from 'react';

import { PettAvatar } from 'pett-componentes';
import { PettBadge } from 'pett-componentes';

import './Chat.css';

// itens: [{ id, titulo, subtitulo, hora, naoLidas, etiqueta, etiquetaCor, foto }]
// foto: URL da foto do avatar (sem foto, ou se ela nao carregar, as iniciais do titulo).
// etiqueta: texto pequeno embaixo da hora (ex.: o responsavel); etiquetaCor: variant do PettBadge (padrao "neutral").
// selecionado: id do item aberto. onSelecionar(item). carregarMais(): chamado quando o fim da lista aparece (se temMais).
function ChatLista(props) {
    const { itens = [], selecionado, onSelecionar, carregarMais, temMais = false, carregando = false, vazio = 'Nenhuma conversa.' } = props;
    const fim = useRef(null);

    useEffect(() => {
        if (!temMais || !carregarMais || !fim.current) return;
        const observador = new IntersectionObserver((entradas) => {
            if (entradas[0].isIntersecting) carregarMais();
        });
        observador.observe(fim.current);
        return () => observador.disconnect();
    }, [temMais, carregarMais, itens.length]);

    return (
        <div className="chat-lista">
            {itens.map((item) => (
                <button type="button" key={item.id} className={'chat-lista-item' + (item.id === selecionado ? ' ativo' : '')} onClick={() => onSelecionar && onSelecionar(item)}>
                    <PettAvatar src={item.foto || null} nome={item.titulo} size="md"/>
                    <div className="chat-lista-centro">
                        <div className="chat-lista-titulo">{item.titulo}</div>
                        <div className="chat-lista-subtitulo">{item.subtitulo}</div>
                    </div>
                    <div className="chat-lista-direita">
                        <span className={'chat-lista-hora' + (item.naoLidas > 0 ? ' destaque' : '')}>{item.hora}</span>
                        {item.naoLidas > 0 ? <PettBadge>{item.naoLidas}</PettBadge> : null}
                        {item.etiqueta ? <PettBadge variant={item.etiquetaCor ?? 'neutral'} outline>{item.etiqueta}</PettBadge> : null}
                    </div>
                </button>
            ))}
            {itens.length === 0 && !carregando ? <div className="chat-vazio">{vazio}</div> : null}
            {carregando ? <div className="chat-vazio">Carregando...</div> : null}
            <div ref={fim} style={{ height: 1 }}/>
        </div>
    );
}

export default ChatLista;
