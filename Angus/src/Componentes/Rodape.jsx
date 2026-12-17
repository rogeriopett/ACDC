//Atualizacoes:
//2026.12.16 - Logo da barra superior (logo_runtime_dark.svg) no lado direito, com 20px de altura (o .barra2 tem 36px fixos).
import Logo from '../Imagens/logo_runtime_dark.svg';

function Rodape() {
    return <>
        <footer className="fixed-bottom">
            <div className="barra2">
                <div className="container-fluid d-flex align-items-center justify-content-between gap-2">
                    <div className="text-truncate">Angus Versão: {(import.meta.env.VITE_VERSAO || '')+'.'+(import.meta.env.VITE_BUILD || '')+'.'+(import.meta.env.VITE_COMPILE || '')}</div>
                    <img src={Logo} height={20} alt="Runtime" className="flex-shrink-0"/>
                </div>
            </div>
        </footer>
    </>
}

export default Rodape;
