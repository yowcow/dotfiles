unset GOROOT

export GOENV_PATH_ORDER=front
#export GOPRIVATE=github.com/voyagegroup

eval "$(goenv init -)"

#if [ ! -z "$GOROOT" ]; then
#    export PATH="$GOROOT/bin:$PATH"
#fi
#if [ ! -z "$GOPATH" ]; then
#    export PATH="$GOPATH/bin:$PATH"
#fi

