//Atualizacoes:
//2026.12.08 - Criado a partir do FormProdutosFotos do Firenet: fotos do produto (ops fotos, foto, inserirfoto, excluirfoto,
//             fotoprincipal e descricaofoto de firenet/produtos). As imagens chegam em base64 (as rotas sao privadas): a lista
//             traz a miniatura e a foto grande e buscada ao abrir no visualizador ou ao baixar.
import { useContext, useEffect, useState } from 'react';

import { PettBadge } from 'pett-componentes';
import { PettButton } from 'pett-componentes';
import { PettFieldText } from 'pett-componentes';
import { PettIf } from 'pett-componentes';
import { PettImageViewer } from 'pett-componentes';
import { PettMensagem } from 'pett-componentes';
import { PettModal } from 'pett-componentes';
import { PettUpload } from 'pett-componentes';

import Api from '../../Api';
import { AuthContext } from '../../Contextos/Auth';
import { baixarBase64, tratarCatch } from '../../Funcoes';

const TAMANHO_MAXIMO = 10 * 1024 * 1024; // o mesmo limite do Phill.

function ProdutosFotos(props) {
    const { produto, showModal, onCloseModal } = props;
    const { logout, empresaSelecionada } = useContext(AuthContext);
    const [ fotos, setFotos ] = useState([]);
    const [ grandes, setGrandes ] = useState({});
    const [ aberta, setAberta ] = useState(null);
    const [ edicao, setEdicao ] = useState(null);
    const [ chaveUpload, setChaveUpload ] = useState(0);

    useEffect(() => {
        if (showModal && produto?.PRO_CODIGO) {
            setFotos([]);
            setGrandes({});
            setAberta(null);
            setChaveUpload((atual) => atual + 1); // limpa a lista do envio anterior.
            executar('fotos', { PRO_CODIGO: produto.PRO_CODIGO });
        }
    }, [showModal, produto?.PRO_CODIGO]);

    function dadosBase(op, campos) {
        const formData = new FormData();
        formData.set('op', op);
        formData.set('empresa', empresaSelecionada.value);
        Object.entries(campos).forEach(([ campo, valor ]) => formData.set(campo, valor ?? ''));
        return formData;
    }

    // as ops das fotos devolvem a lista atualizada.
    async function executar(op, campos) {
        try {
            const response = await Api.post('firenet/produtos', dadosBase(op, campos));
            if (response.data.erro === 'S') throw response;
            setFotos(response.data.msg ?? []);
            return true;
        } catch (error) {
            tratarCatch('ProdutosFotos ' + op, error, logout);
            return false;
        }
    }

    // envio de cada arquivo pelo Api (mantem a URL e o token); a resposta e a lista atualizada.
    async function enviar(arquivo, progresso, sinal) {
        const formData = dadosBase('inserirfoto', { PRO_CODIGO: produto.PRO_CODIGO });
        formData.set('arquivo', arquivo);
        const response = await Api.post('firenet/produtos', formData, {
            signal: sinal,
            onUploadProgress: (evento) => { if (evento.total) progresso(Math.round(evento.loaded * 100 / evento.total)); },
        });
        if (response.data.token === 'expirado') { logout(); throw new Error('Sessão expirada.'); }
        if (response.data.erro === 'S') throw new Error(response.data.msg);
        setFotos(response.data.msg ?? []);
        return response.data.msg;
    }

    async function carregarGrande(foto) {
        if (grandes[foto.PRF_CODIGO]) return grandes[foto.PRF_CODIGO];
        try {
            const response = await Api.post('firenet/produtos', dadosBase('foto', { PRF_CODIGO: foto.PRF_CODIGO }));
            if (response.data.erro === 'S') throw response;
            setGrandes((atual) => ({ ...atual, [foto.PRF_CODIGO]: response.data.msg.ARQUIVO }));
            return response.data.msg.ARQUIVO;
        } catch (error) {
            tratarCatch('ProdutosFotos foto', error, logout);
            return null;
        }
    }

    function abrir(indice) {
        setAberta(indice);
        if (fotos[indice]) carregarGrande(fotos[indice]);
    }

    async function baixar(foto) {
        const arquivo = await carregarGrande(foto);
        if (arquivo) baixarBase64(arquivo, foto.PRF_ARQUIVO || 'foto.jpg', 'image/jpeg');
    }

    async function excluir(foto) {
        const confirmou = await PettMensagem.confirmar('Excluir a foto?', foto.PRF_DESCRICAO || foto.PRF_ARQUIVO);
        if (confirmou) executar('excluirfoto', { PRF_CODIGO: foto.PRF_CODIGO });
    }

    async function principal(foto) {
        const confirmou = await PettMensagem.confirmar('Definir como foto principal?', foto.PRF_DESCRICAO || foto.PRF_ARQUIVO);
        if (confirmou) executar('fotoprincipal', { PRF_CODIGO: foto.PRF_CODIGO });
    }

    async function salvarDescricao() {
        const ok = await executar('descricaofoto', { PRF_CODIGO: edicao.PRF_CODIGO, PRF_DESCRICAO: edicao.PRF_DESCRICAO });
        if (ok) setEdicao(null);
    }

    const imagem = (base64) => 'data:image/jpeg;base64,' + base64;
    const imagens = fotos.map((foto) => ({
        src: grandes[foto.PRF_CODIGO] ? imagem(grandes[foto.PRF_CODIGO]) : (foto.MINIATURA ? imagem(foto.MINIATURA) : ''),
        alt: foto.PRF_DESCRICAO,
    }));

    return <>
        <PettModal show={showModal} title="Fotos do Produto" size="lg" position="top" fechar={false}>
            <div className="row g-1 mb-2">
                <div className="col-12">Produto: <strong>{produto?.PRO_CODIGO} - {produto?.PRO_NOME}</strong></div>
            </div>

            <PettUpload key={chaveUpload} enviar={enviar} extensoes={['jpg', 'jpeg', 'png']} tamanhoMaximo={TAMANHO_MAXIMO}
                texto="Arraste as fotos aqui ou clique para escolher (JPG ou PNG, até 10 MB)" className="mb-3"/>

            <PettIf condicional={fotos.length === 0}>
                <div className="text-center py-3">Nenhuma foto para este produto.</div>
            </PettIf>

            <div className="row g-2">
                {fotos.map((foto, indice) => (
                    <div className="col-6 col-md-4 col-lg-3" key={foto.PRF_CODIGO}>
                        <div className="border rounded p-1 h-100 d-flex flex-column">
                            <PettIf condicional={!!foto.MINIATURA}>
                                <img src={imagem(foto.MINIATURA)} alt={foto.PRF_DESCRICAO} className="w-100 rounded" style={{ aspectRatio: '1 / 1', objectFit: 'cover', cursor: 'zoom-in' }} onClick={() => abrir(indice)}/>
                            </PettIf>
                            <PettIf condicional={!foto.MINIATURA}>
                                <div className="w-100 d-flex align-items-center justify-content-center text-center small" style={{ aspectRatio: '1 / 1' }}>Arquivo da foto não encontrado</div>
                            </PettIf>
                            <div className="small mt-1 text-truncate" title={foto.PRF_DESCRICAO}>{foto.PRF_DESCRICAO}</div>
                            <div className="d-flex align-items-center gap-1 mt-auto pt-1">
                                <PettIf condicional={foto.PRF_PRINCIPAL === 'S'}>
                                    <PettBadge variant="green">Principal</PettBadge>
                                </PettIf>
                                <div className="ms-auto d-flex gap-1">
                                    <PettButton icone="favorite" size="sm" redondo click={() => principal(foto)} disabled={foto.PRF_PRINCIPAL === 'S'}/>
                                    <PettButton icone="pencil" size="sm" redondo click={() => setEdicao({ PRF_CODIGO: foto.PRF_CODIGO, PRF_DESCRICAO: foto.PRF_DESCRICAO ?? '' })}/>
                                    <PettButton icone="download1" size="sm" redondo click={() => baixar(foto)} disabled={!foto.MINIATURA}/>
                                    <PettButton icone="trash_can" size="sm" redondo click={() => excluir(foto)}/>
                                </div>
                            </div>
                        </div>
                    </div>
                ))}
            </div>

            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-end">
                    <PettButton caption="Fechar" icone="cancel" click={() => onCloseModal()}/>
                </div>
            </PettModal.Footer>
        </PettModal>

        <PettModal show={!!edicao} title="Descrição da Foto" size="md" fechar={false}>
            <div className="row g-1">
                <PettFieldText size="col-12" label="DESCRIÇÃO" name="PRF_DESCRICAO" value={edicao?.PRF_DESCRICAO ?? ''} set={setEdicao} length={80} upper/>
            </div>
            <PettModal.Footer>
                <div className="w-100 d-flex justify-content-end gap-1">
                    <PettButton caption="Salvar" icone="checkmark" click={salvarDescricao}/>
                    <PettButton caption="Cancelar" icone="cancel" click={() => setEdicao(null)}/>
                </div>
            </PettModal.Footer>
        </PettModal>

        <PettImageViewer imagens={imagens} indice={aberta} onChange={abrir} onClose={() => setAberta(null)}/>
    </>
}

export default ProdutosFotos;
