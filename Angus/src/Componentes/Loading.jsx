//Atualizacoes:
//2026.12.16 - Spinner no meio do espaco que sobra na tela (entre onde o Loading comeca e o rodape fixo), e nao no meio de um
//             bloco de 100vh abaixo do conteudo.
import { useLayoutEffect, useRef, useState } from 'react';

import { PettIcon } from 'pett-componentes';

const ALTURA_MINIMA = 140;

function Loading({ status }) {
    const ref = useRef(null);
    const [ altura, setAltura ] = useState(ALTURA_MINIMA);

    useLayoutEffect(() => {
        if (!status) return;
        function medir() {
            if (!ref.current) return;
            const topo = ref.current.getBoundingClientRect().top;
            const rodape = document.querySelector('footer.fixed-bottom')?.offsetHeight ?? 0;
            setAltura(Math.max(ALTURA_MINIMA, window.innerHeight - topo - rodape));
        }
        medir();
        window.addEventListener('resize', medir);
        return () => window.removeEventListener('resize', medir);
    }, [status]);

    if (!status) return null;
    return (
        <div ref={ref} className="d-flex justify-content-center align-items-center" style={{ height: altura }}>
            <PettIcon name="runtime_spinner" size="96"/>
        </div>
    );
}

export default Loading;
