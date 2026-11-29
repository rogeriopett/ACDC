//Atualizacoes:
//2026.11.17 - Trocado o IfComponent local pelo PettIf do pett-componentes.
//2026.11.17 - Botoes (react-bootstrap Button, <button> e Link com classe btn) trocados pelo PettButton do pett-componentes.
//2026.11.18 - Cores seguem o tema do pett-componentes (classes do Global.css no lugar das cores fixas do Bootstrap).
//2026.11.18 - Removidas classes que nao existem em nenhum CSS (sup-reset, lh-2, topspace-*; text-trucate corrigido para text-truncate).
//2026.11.18 - Imports reorganizados (externos; pett-componentes em ordem alfabetica; Api, contextos, hooks, componentes, outros e CSS).
//2026.11.27 - Mensagem de registro nao encontrado com o componente local NaoEncontrado (PettIcon no lugar do fa-record-vinyl; sem vh-100).
//2026.11.27 - Loading tirado de dentro da barra do topo (sticky), onde cobria a tela; fica abaixo da barra, como nas outras telas.
//2026.11.28 - Dados so de leitura (ul/li/p/sup) trocados pelo PettFieldView dentro do PettFieldGroup do pett-componentes; valores em R$ com o formatarReais (no lugar do NumericFormat).
import { useEffect, useState, useContext } from 'react';
import { Link, useNavigate, useParams } from 'react-router-dom';

import { PettButton } from 'pett-componentes';
import { PettFieldGroup } from 'pett-componentes';
import { PettFieldView } from 'pett-componentes';
import { PettIf } from 'pett-componentes';

import Api from '../Api';
import { AuthContext } from '../Contextos/Auth';
import Carrossel from '../Componentes/Carrossel';
import ProdutoHeader from '../Componentes/ProdutoHeader';
import Loading from '../Componentes/Loading';
import NaoEncontrado from '../Componentes/NaoEncontrado';
import { formatarDataStr, formatarReais, tratarCatch } from '../Funcoes';

function Produto(props) {
    const { logout } = useContext(AuthContext);
    const { id } = useParams();
    const navigate = useNavigate();
    const [ produto, setProduto ] = useState({});
    const [ imagens, setImagens ] = useState([]);
    const [ carregando, setCarregando ] = useState(false);

    async function VerProduto() {
        setCarregando(true);    
        var formData = new FormData();
        formData.set('op', 'visualizar');
        formData.set('PRO_CODIGO', id);
        try {
            const response = await Api.post('firenet/produtos',formData);
            if (response.data.erro==='N') {
                setProduto(response.data.msg);
                setImagens(response.data.msg.FOTOS);              
            } else {
                setProduto({PRO_CODIGO:0});
                setImagens([]);                
                if (response.data.token==='expirado') {
                    logout();
                } 
            }
            setCarregando(false);
        } catch (error) {
            tratarCatch('Produto visualizar',error,logout);
            setCarregando(false);
        }
    }   
   
    useEffect(() => {
        VerProduto();
        // eslint-disable-next-line
    },[]);

    function Botoes1() {
        return <>
            <div className="col-6">
                <PettButton className="w-100" variant="green" icone="vintage_camera" caption="Fotos" link={'/produtofotos/'+id} size="lg" icoSize="24"/>
            </div>
            <div className="col-6">
                <PettButton className="w-100" variant="green" icone="vintage_camera" caption="Add Fotos" link={'/produtofotosenviar/'+id} size="lg" icoSize="24"/>
            </div> 
        </>
    }

    return <>    
        <div className="barra-tema sticky-top">
            <div className="container-fluid limit-width p-0">
                <div className="row">
                    <div className="col-12 limit-height d-flex justify-content-between align-items-center">
                        <div>
                            <Link to="" onClick={() => navigate(-1)} className="link-icone"><i className="fa fa-2x fa-fw fa-chevron-left mx-2"></i></Link>
                        </div>
                        <div className="flex-grow-1 text-truncate"><p className="text-truncate fw-bold text-center mt-3">DETALHES DO PRODUTO</p></div>
                        <div>
                            <div className="link-icone me-3">&nbsp;</div>
                        </div>
                    </div>
                </div>
            </div>
        </div>

        <Loading status={carregando}/>
        <NaoEncontrado show={!carregando && produto.PRO_CODIGO<=0} mensagem="Não foi possível localizar o produto."/>
        <PettIf condicional={produto.PRO_CODIGO>0}>
            <div className="container-fluid limit-width py-2">
                <PettIf condicional={ imagens.length > 0 }>
                    <div className="container limit-width p-0 pb-2">
                        <Carrossel fotos={imagens} />
                    </div>
                </PettIf>
                <ProdutoHeader 
                    imagens={imagens}
                    PRF_ARQUIVO={produto.PRF_ARQUIVO}
                    PRO_CODIGO={produto.PRO_CODIGO}
                    PRO_ESTOQUEATUAL={produto.PRO_ESTOQUEATUAL}
                    PRO_NOME={produto.PRO_NOME}
                    PRO_PRECOVENDA={produto.PRO_PRECOVENDA}
                    PRO_UNIDADE={produto.PRO_UNIDADE}
                />
                <PettFieldGroup className="mb-3">
                    <PettFieldView label="FAMÍLIA" value={produto.FAM_DESCRICAO}/>
                    <PettFieldView label="GRUPO" value={produto.GRU_DESCRICAO}/>
                    <PettFieldView size="col-6" label="STATUS" value={produto.PRO_STATUS}/>
                    <PettFieldView size="col-6" label="PREÇO DE VENDA"><span className="fw-bold texto-vermelho">{formatarReais(produto.PRO_PRECOVENDA)}</span></PettFieldView>
                    <PettFieldView size="col-6" label="TABELA 01" value={formatarReais(produto.PRO_PRECO1)}/>
                    <PettFieldView size="col-6" label="TABELA 02" value={formatarReais(produto.PRO_PRECO2)}/>
                    <PettFieldView size="col-6" label="TABELA 03" value={formatarReais(produto.PRO_PRECO3)}/>
                    <PettFieldView size="col-6" label="TABELA 04" value={formatarReais(produto.PRO_PRECO4)}/>
                    <PettFieldView size="col-6" label="TABELA 05" value={formatarReais(produto.PRO_PRECO5)}/>
                    <PettFieldView size="col-6" label="TABELA 06" value={formatarReais(produto.PRO_PRECO6)}/>
                    <PettFieldView size="col-6" label="DATA CADASTRO" value={`${formatarDataStr(produto.PRO_DTCADASTRO)} ${produto.PRO_HRCADASTRO ?? ''}`}/>
                    <PettFieldView size="col-6" label="DATA ATUALIZAÇÃO" value={`${formatarDataStr(produto.PRO_DTATUALIZACAO)} ${produto.PRO_HRATUALIZACAO ?? ''}`}/>
                    <PettFieldView label="DETALHES"><section dangerouslySetInnerHTML={{ __html: produto.PRO_DESCRICAO || '-' }} /></PettFieldView>
                </PettFieldGroup>
                <div className="row gx-2 mb-5">
                    <Botoes1 />
                </div>             
            </div>
        </PettIf>
    </>
}

export default Produto;