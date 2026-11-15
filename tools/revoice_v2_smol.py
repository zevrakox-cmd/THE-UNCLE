"""CPU-only native Urdu audition; pinned Smol Urdu and MIT WavTokenizer.

Uses ordinary Transformers eager attention instead of CUDA-only Liger kernels.
No model code is downloaded into the project; no production voice is replaced.
"""
from pathlib import Path
import argparse, json, sys, time
import numpy as np
import soundfile as sf
import torch
from transformers import AutoModelForCausalLM, AutoTokenizer
from revoice_v2 import ROOT, STAGE, REVIEW, cases, finish, assess, write_json, digest

BASE=ROOT.parent/'tts_local/models/smol-urdu'
sys.path.insert(0,str(BASE/'codec_source'))

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--only',default='calm_noor,hiding_noor,warm_chachu,menacing_chachu,farhan,radio')
    args=parser.parse_args()
    torch.set_num_threads(4)
    tokenizer=AutoTokenizer.from_pretrained(BASE/'model',local_files_only=True)
    model=AutoModelForCausalLM.from_pretrained(BASE/'model',local_files_only=True,torch_dtype=torch.float32,attn_implementation='eager').eval()
    if model.config.vocab_size!=len(tokenizer):
        raise ValueError('Tokenizer and model vocabulary differ; do not randomly initialize speech tokens')
    from decoder import WavTokenizer
    config=BASE/'codec_source/configs/wavtokenizer_smalldata_frame75_3s_nq1_code4096_dim512_kmeans200_attn.yaml'
    codec=WavTokenizer.from_hparams0802(str(config))
    checkpoint=torch.load(BASE/'codec/wavtokenizer_large_speech_320_v2.ckpt',map_location='cpu',weights_only=True)
    codec.load_state_dict({k:v for k,v in checkpoint['state_dict'].items() if k.startswith(('backbone.','head.','feature_extractor.'))},strict=True)
    del checkpoint
    codec.eval()
    output=STAGE/'auditions/smol';output.mkdir(parents=True,exist_ok=True)
    print('Smol Urdu + WavTokenizer loaded; CPU float32, fixed seed1729, original single speaker',flush=True)
    for row in [r for r in cases() if r['lang']=='ur' and r['label'] in args.only.split(',')]:
        stem=row['label']+'__smol';meta=output/(stem+'.json')
        if meta.exists():continue
        t0=time.monotonic();source=output/(stem+'.wav');dest=REVIEW/'samples/ur'/(stem+'.ogg')
        if not source.exists():
            torch.manual_seed(1729);np.random.seed(1729)
            prompt=f"<|im_start|>user\nConvert the text to speech:<|TEXT_UNDERSTANDING_START|>{row['text']}<|TEXT_UNDERSTANDING_END|><|im_end|>\n<|im_start|>assistant\n<|SPEECH_GENERATION_START|>"
            tokens=tokenizer.encode(prompt,return_tensors='pt')
            with torch.inference_mode():
                generated=model.generate(input_ids=tokens,attention_mask=torch.ones_like(tokens),max_new_tokens=1800,do_sample=True,temperature=1.0,top_p=.9,repetition_penalty=2.0,eos_token_id=tokenizer.convert_tokens_to_ids('<|SPEECH_GENERATION_END|>'),pad_token_id=2)
                tail=tokenizer.convert_ids_to_tokens(generated[0,tokens.shape[-1]:])
                codes=[int(t[4:-2]) for t in tail if t.startswith('<|s_') and t.endswith('|>')]
                if not codes:raise ValueError('No audio tokens')
                features=codec.codes_to_features(torch.tensor(codes,dtype=torch.long).unsqueeze(0))
                samples=codec.decode(features,bandwidth_id=torch.tensor([0])).reshape(-1).cpu().numpy()
            sf.write(source,samples,24000,subtype='PCM_24')
        stats=finish(source,dest,'whisper' in row['direction']);qa=assess(row,dest,stats)
        record=dict(row,engine='Smol Urdu135M + WavTokenizer',voice='original single speaker; no character/whisper control',seed=1729,takes_tried=1,file=dest.relative_to(ROOT).as_posix(),raw=str(source),sha256=digest(dest),qa=qa,elapsed_seconds=time.monotonic()-t0,
                    model_revision='07316aa962ba985c7844560930e0f83a68914724',codec_revision='f0eafde4078a49b3875d79d33632a252dcd02f60',codec_source_revision='5cf440d91ac420ca338f117b7003a77450d64730')
        write_json(meta,record);print('SMOL',row['label'],'WER',round(qa['wer'],3),'rate',round(qa['words_per_second'],2),'failures',qa['failures'],'elapsed',round(record['elapsed_seconds'],1),flush=True)

if __name__=='__main__':main()
